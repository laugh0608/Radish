import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../config/app_environment.dart';

enum InstanceDiscoveryFailure implements Exception {
  invalidAddress,
  untrustedCertificate,
  secureConnectionFailed,
  timeout,
  network,
  redirect,
  unavailable,
  unsupported,
  invalidResponse,
  responseTooLarge,
  incompatibleProtocol,
  missingCapability,
  issuerMismatch,
}

typedef ServerIdentity = ({String origin, String instanceId, String issuer});

extension ServerIdentityJson on ServerIdentity {
  Map<String, String> toJson() => {
        'origin': origin,
        'instanceId': instanceId,
        'issuer': issuer,
      };

  // 存储的标识只用于与匿名发现结果比对，不能用它指定认证请求地址。
  static ServerIdentity? fromJson(Object? value) {
    if (value
        case {
          'origin': final String origin,
          'instanceId': final String instanceId,
          'issuer': final String issuer,
        }) {
      if (NativeInstanceDiscovery.isValidInstanceId(instanceId) &&
          issuer == '$origin/') {
        return (origin: origin, instanceId: instanceId, issuer: issuer);
      }
    }
    return null;
  }
}

/// 已通过协议校验的实例。
final class DiscoveredNativeInstance {
  const DiscoveredNativeInstance._(this.gateway, this.instanceId, this.issuer);

  final Uri gateway;
  final String instanceId;
  final String issuer;

  ServerIdentity get identity =>
      (origin: gateway.origin, instanceId: instanceId, issuer: issuer);
}

final class NativeInstanceDiscovery {
  const NativeInstanceDiscovery(this.environment, {this.expected});

  final AppEnvironment environment;
  final ServerIdentity? expected;
  static const _deadline = Duration(seconds: 5);
  static const _maxBytes = 8 * 1024;
  static const _protocol = 1;
  static const _requiredCapabilities = {
    'oidc-code-s256',
    'authorization-response-iss',
  };
  static final _originPattern = RegExp(
    r'^https://([a-z0-9.-]+)(?::([1-9][0-9]{0,4}))?/?$',
    caseSensitive: false,
  );
  static final _numericSuffix = RegExp(r'^(0x[0-9a-f]+|[0-9]+)$');
  static final _uuidPattern = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  );

  Future<ServerIdentity> verifyCurrent() async {
    final target = parseGateway(environment.gatewayBaseUrl);
    if (parseGateway(environment.authBaseUrl) != target ||
        parseGateway(environment.apiBaseUrl) != target) {
      throw InstanceDiscoveryFailure.issuerMismatch;
    }
    final identity = (await discover(target.origin)).identity;
    if (expected != null && identity != expected) {
      throw InstanceDiscoveryFailure.issuerMismatch;
    }
    return identity;
  }

  ServerIdentity? decodeStoredIdentity(String value) {
    try {
      final identity = ServerIdentityJson.fromJson(jsonDecode(value));
      if (identity != null &&
          identity.origin == parseGateway(identity.origin).origin) {
        return identity;
      }
      return null;
    } on FormatException {
      return null;
    } on InstanceDiscoveryFailure {
      return null;
    }
  }

  Future<DiscoveredNativeInstance> discover(String address) async {
    final gateway = parseGateway(address);
    // 候选实例不能继承当前会话的 Cookie、令牌解析器或开发证书例外。
    final client = HttpClient()
      ..autoUncompress = false
      ..connectionTimeout = _deadline;
    try {
      return await _request(client, gateway).timeout(_deadline);
    } on TimeoutException {
      throw InstanceDiscoveryFailure.timeout;
    } on CertificateException {
      throw InstanceDiscoveryFailure.untrustedCertificate;
    } on TlsException {
      // 握手可能在收到证书前中断，不能仅凭 HandshakeException 判定证书不可信。
      throw InstanceDiscoveryFailure.secureConnectionFailed;
    } on FormatException {
      throw InstanceDiscoveryFailure.invalidResponse;
    } on HttpException {
      throw InstanceDiscoveryFailure.invalidResponse;
    } on IOException {
      throw InstanceDiscoveryFailure.network;
    } finally {
      client.close(force: true);
    }
  }

  static bool isValidInstanceId(String id) =>
      _uuidPattern.hasMatch(id) && id != '00000000-0000-0000-0000-000000000000';

  Uri parseGateway(String address) {
    // 先检查原始输入，避免 URI 规范化抹去路径或空端口。
    final match = _originPattern.firstMatch(address);
    if (match == null) {
      throw InstanceDiscoveryFailure.invalidAddress;
    }
    final host = match[1]!.toLowerCase();
    final port = int.parse(match[2] ?? '443');
    final local = environment.name == 'development' && host == 'localhost';
    // 排除 127.1 和 0x7f.0x1 等可能被解析成 IP 的缩写。
    final dns = AppEnvironment.isDistributionGatewayHost(host) &&
        !_numericSuffix.hasMatch(host.split('.').last);
    if (port > 65535 || !(local || dns)) {
      throw InstanceDiscoveryFailure.invalidAddress;
    }
    return Uri(scheme: 'https', host: host, port: port, path: '/');
  }

  Future<DiscoveredNativeInstance> _request(
      HttpClient client, Uri gateway) async {
    final request =
        await client.getUrl(gateway.resolve('/connect/radish-instance'));
    request.followRedirects = false;
    request.headers.set(HttpHeaders.acceptHeader, 'application/json');
    request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
    final response = await request.close();
    final status = response.statusCode;
    if (status >= 300 && status < 400) {
      throw InstanceDiscoveryFailure.redirect;
    }
    if (status == HttpStatus.notFound) {
      throw InstanceDiscoveryFailure.unsupported;
    }
    if (status != HttpStatus.ok) {
      throw InstanceDiscoveryFailure.unavailable;
    }

    final types = response.headers[HttpHeaders.contentTypeHeader];
    final encodings = response.headers[HttpHeaders.contentEncodingHeader];
    if (types == null ||
        types.length != 1 ||
        (encodings != null &&
            (encodings.length != 1 ||
                encodings.single.toLowerCase() != 'identity'))) {
      throw InstanceDiscoveryFailure.invalidResponse;
    }
    final type = ContentType.parse(types.single);
    if (type.mimeType != 'application/json' ||
        (type.charset != null && type.charset!.toLowerCase() != 'utf-8')) {
      throw InstanceDiscoveryFailure.invalidResponse;
    }

    if (response.contentLength > _maxBytes) {
      throw InstanceDiscoveryFailure.responseTooLarge;
    }
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response) {
      if (chunk.length > _maxBytes - bytes.length) {
        throw InstanceDiscoveryFailure.responseTooLarge;
      }
      bytes.add(chunk);
    }
    return _validate(gateway, jsonDecode(utf8.decode(bytes.takeBytes())));
  }

  DiscoveredNativeInstance _validate(Uri gateway, Object? document) {
    if (document is! Map<String, dynamic> ||
        document['voProduct'] != 'radish') {
      throw InstanceDiscoveryFailure.invalidResponse;
    }
    final id = document['voInstanceId'];
    final issuer = document['voIssuer'];
    final min = document['voProtocolMin'];
    final max = document['voProtocolMax'];
    final capabilities = document['voCapabilities'];
    if (id is! String ||
        !isValidInstanceId(id) ||
        issuer is! String ||
        min is! int ||
        max is! int ||
        min < 1 ||
        max < min ||
        capabilities is! List ||
        capabilities.any((value) => value is! String || value.isEmpty)) {
      throw InstanceDiscoveryFailure.invalidResponse;
    }
    if (issuer != gateway.toString()) {
      throw InstanceDiscoveryFailure.issuerMismatch;
    }
    if (min > _protocol || max < _protocol) {
      throw InstanceDiscoveryFailure.incompatibleProtocol;
    }
    if (!_requiredCapabilities.every(capabilities.contains)) {
      throw InstanceDiscoveryFailure.missingCapability;
    }
    return DiscoveredNativeInstance._(gateway, id, issuer);
  }
}
