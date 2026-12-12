import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../config/app_environment.dart';

enum InstanceDiscoveryFailure implements Exception {
  invalidAddress,
  untrustedCertificate,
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

/// 已通过协议校验的实例。用户选择和登录在后续流程中完成。
final class DiscoveredNativeInstance {
  const DiscoveredNativeInstance._(this.gateway, this.instanceId, this.issuer);

  final Uri gateway;
  final String instanceId;
  final String issuer;
}

final class NativeInstanceDiscovery {
  const NativeInstanceDiscovery(this.environment);

  final AppEnvironment environment;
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
    } on TlsException {
      throw InstanceDiscoveryFailure.untrustedCertificate;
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
