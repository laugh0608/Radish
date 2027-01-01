import 'dart:convert';
import 'dart:io';

import '../config/app_environment.dart';

typedef JsonFactory<T> = T Function(Object? json);
typedef BearerTokenResolver = Future<String?> Function({
  String? rejectedAccessToken,
  required bool forceRefresh,
});

class RadishApiClientException implements Exception {
  const RadishApiClientException(
    this.message, {
    this.statusCode,
    this.code,
  });

  final String message;
  final int? statusCode;
  final String? code;

  @override
  String toString() {
    return 'RadishApiClientException(statusCode: $statusCode, code: $code, message: $message)';
  }
}

abstract class RadishApiClient {
  Future<T> get<T>({
    required Uri uri,
    required JsonFactory<T> decode,
    String? bearerToken,
  });

  Future<T> post<T>({
    required Uri uri,
    required Object? body,
    required JsonFactory<T> decode,
    String? bearerToken,
  });

  Future<T> put<T>({
    required Uri uri,
    required Object? body,
    required JsonFactory<T> decode,
    String? bearerToken,
  });
}

/// 一次实例装配只使用一个作用域。写入计数包含取令牌和 401 重试。
final class InstanceRequestScope {
  final _clients = <HttpClient>{};
  int _writes = 0;
  bool _switching = false;
  bool _retired = false;

  bool beginSwitch() {
    if (_writes != 0 || _switching || _retired) return false;
    _switching = true;
    return true;
  }

  void cancelSwitch() => _switching = false;

  void retire() {
    _retired = true;
    for (final client in _clients) {
      client.close(force: true);
    }
    _clients.clear();
  }

  void _checkActive() {
    if (_retired) throw const RadishApiClientException('服务器已切换。');
  }

  void _begin(String method) {
    _checkActive();
    if (_switching) throw const RadishApiClientException('正在切换服务器，请稍后重试。');
    if (method != 'GET') ++_writes;
  }

  void _end(String method) {
    if (method != 'GET') --_writes;
  }
}

class HttpRadishApiClient implements RadishApiClient {
  const HttpRadishApiClient({
    required this.environment,
    this.bearerTokenResolver,
    this.sessionEpoch,
    this.requestScope,
  }) : _singleInstanceUserId = null;

  // 单站会话也要阻止旧请求跨账号重放，保留该宿主原有的连接与证书策略。
  const HttpRadishApiClient.singleInstanceSession({
    required this.environment,
    required BearerTokenResolver this.bearerTokenResolver,
    required int Function() this.sessionEpoch,
    required String? Function() userId,
  })  : requestScope = null,
        _singleInstanceUserId = userId;

  final String? Function()? _singleInstanceUserId;
  bool get _singleInstanceSession => _singleInstanceUserId != null;

  (int, String?)? get _currentOwner {
    final epoch = sessionEpoch?.call();
    return epoch == null ? null : (epoch, _singleInstanceUserId?.call());
  }

  final AppEnvironment environment;
  final BearerTokenResolver? bearerTokenResolver;
  final int Function()? sessionEpoch;
  final InstanceRequestScope? requestScope;

  @override
  Future<T> get<T>({
    required Uri uri,
    required JsonFactory<T> decode,
    String? bearerToken,
  }) async {
    return _send(
      method: 'GET',
      uri: uri,
      decode: decode,
      bearerToken: bearerToken,
    );
  }

  @override
  Future<T> post<T>({
    required Uri uri,
    required Object? body,
    required JsonFactory<T> decode,
    String? bearerToken,
  }) async {
    return _send(
      method: 'POST',
      uri: uri,
      decode: decode,
      bearerToken: bearerToken,
      body: body,
    );
  }

  @override
  Future<T> put<T>({
    required Uri uri,
    required Object? body,
    required JsonFactory<T> decode,
    String? bearerToken,
  }) async {
    return _send(
      method: 'PUT',
      uri: uri,
      decode: decode,
      bearerToken: bearerToken,
      body: body,
    );
  }

  Future<T> _send<T>({
    required String method,
    required Uri uri,
    required JsonFactory<T> decode,
    String? bearerToken,
    Object? body,
  }) async {
    requestScope?._begin(method);
    try {
      return await _sendWithRefresh(
        method: method,
        uri: uri,
        decode: decode,
        bearerToken: bearerToken,
        body: body,
      );
    } finally {
      requestScope?._end(method);
    }
  }

  Future<T> _sendWithRefresh<T>({
    required String method,
    required Uri uri,
    required JsonFactory<T> decode,
    String? bearerToken,
    Object? body,
  }) async {
    final requestedBearerToken = _normalizeBearerToken(bearerToken);
    final owner = requestedBearerToken == null ? null : _currentOwner;
    if (!_singleInstanceSession &&
        (owner != null || requestScope != null) &&
        ((requestedBearerToken != null && uri.scheme != 'https') ||
            uri.userInfo.isNotEmpty ||
            uri.origin != Uri.parse(environment.gatewayBaseUrl).origin)) {
      throw const RadishApiClientException('请求地址与登录服务器不一致。');
    }
    final effectiveBearerToken = await _resolveBearerToken(
      requestedBearerToken,
      forceRefresh: false,
    );

    try {
      return await _sendOnce(
        owner: owner,
        method: method,
        uri: uri,
        decode: decode,
        bearerToken: effectiveBearerToken,
        body: body,
      );
    } on RadishApiClientException catch (error) {
      if (error.statusCode != HttpStatus.unauthorized ||
          requestedBearerToken == null ||
          bearerTokenResolver == null) {
        rethrow;
      }

      _checkOwner(owner);
      final refreshedBearerToken = await _resolveBearerToken(
        effectiveBearerToken,
        forceRefresh: true,
      );
      return _sendOnce(
        owner: owner,
        method: method,
        uri: uri,
        decode: decode,
        bearerToken: refreshedBearerToken,
        body: body,
      );
    }
  }

  void _checkOwner((int, String?)? owner) {
    requestScope?._checkActive();
    if (owner != null && owner != _currentOwner) {
      throw const RadishApiClientException('登录会话已变更，请重试。');
    }
  }

  Future<T> _sendOnce<T>({
    required (int, String?)? owner,
    required String method,
    required Uri uri,
    required JsonFactory<T> decode,
    String? bearerToken,
    Object? body,
  }) async {
    _checkOwner(owner);
    final client = HttpClient();
    requestScope?._clients.add(client);
    if ((owner == null || _singleInstanceSession) &&
        environment.allowLocalDevelopmentCertificates) {
      client.badCertificateCallback = (certificate, host, port) {
        return environment.allowsBadCertificate(host, port);
      };
    }

    try {
      final request = switch (method) {
        'POST' => await client.postUrl(uri),
        'PUT' => await client.putUrl(uri),
        _ => await client.getUrl(uri),
      };
      _checkOwner(owner);
      if (!_singleInstanceSession && (owner != null || requestScope != null)) {
        request.followRedirects = false;
      }
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      if (bearerToken != null && bearerToken.trim().isNotEmpty) {
        request.headers.set(
          HttpHeaders.authorizationHeader,
          'Bearer ${bearerToken.trim()}',
        );
      }
      if (method == 'POST' || method == 'PUT') {
        request.headers.contentType = ContentType.json;
        request.write(jsonEncode(body ?? const <String, Object?>{}));
      }

      final response = await request.close();
      _checkOwner(owner);
      final responseBody = await response.transform(utf8.decoder).join();
      _checkOwner(owner);
      final statusCode = response.statusCode;
      if (responseBody.isEmpty) {
        throw RadishApiClientException(
          _buildHttpFailureMessage(
            statusCode: statusCode,
            path: uri.path,
          ),
          statusCode: statusCode,
        );
      }

      final Object? payload;
      try {
        payload = jsonDecode(responseBody);
      } on FormatException catch (error) {
        if (!_isHttpSuccess(statusCode)) {
          throw RadishApiClientException(
            _buildHttpFailureMessage(
              statusCode: statusCode,
              path: uri.path,
              fallbackMessage: responseBody,
            ),
            statusCode: statusCode,
          );
        }

        throw RadishApiClientException(
          '响应解析失败：${error.message}',
          statusCode: statusCode,
        );
      }

      if (payload is! Map) {
        throw RadishApiClientException(
          _isHttpSuccess(statusCode)
              ? '接口返回格式异常：${uri.path}'
              : _buildHttpFailureMessage(
                  statusCode: statusCode,
                  path: uri.path,
                ),
          statusCode: statusCode,
        );
      }

      final envelope =
          Map<String, Object?>.from(payload.cast<Object?, Object?>());
      final envelopeStatusCode = _readInt(
            _readEnvelopeValue(envelope, const [
              'statusCode',
              'StatusCode',
              'status',
            ]),
          ) ??
          statusCode;
      final isSuccess = _readBool(
        _readEnvelopeValue(envelope, const [
          'isSuccess',
          'IsSuccess',
          'success',
          'Success',
        ]),
      );
      final message = _readString(
            _readEnvelopeValue(envelope, const [
              'messageInfo',
              'MessageInfo',
              'message',
              'Message',
              'title',
              'Title',
            ]),
          ) ??
          _buildHttpFailureMessage(
            statusCode: envelopeStatusCode,
            path: uri.path,
          );
      final code = _readString(
        _readEnvelopeValue(envelope, const [
          'code',
          'Code',
          'error',
          'Error',
        ]),
      );

      if (isSuccess == null && _isHttpSuccess(statusCode)) {
        throw RadishApiClientException(
          '接口返回格式异常：${uri.path}',
          statusCode: statusCode,
        );
      }

      if (isSuccess != true || !_isHttpSuccess(statusCode)) {
        throw RadishApiClientException(
          message,
          statusCode: envelopeStatusCode,
          code: code,
        );
      }

      return decode(
        _readEnvelopeValue(envelope, const [
          'responseData',
          'ResponseData',
          'data',
          'Data',
        ]),
      );
    } on TlsException {
      _checkOwner(owner);
      // 握手可能在收到证书前中断。交给页面现有的失败状态，不回显底层诊断。
      throw const RadishApiClientException(
        '无法建立安全连接，请检查网络、服务器地址和证书。',
      );
    } on SocketException catch (error) {
      _checkOwner(owner);
      throw RadishApiClientException(
        '网络连接失败：${error.message}',
      );
    } on IOException {
      _checkOwner(owner);
      rethrow;
    } on FormatException catch (error) {
      throw RadishApiClientException(
        '响应解析失败：${error.message}',
      );
    } finally {
      requestScope?._clients.remove(client);
      client.close(force: true);
    }
  }

  Future<String?> _resolveBearerToken(
    String? bearerToken, {
    required bool forceRefresh,
  }) async {
    if (bearerToken == null) {
      return null;
    }

    final resolver = bearerTokenResolver;
    if (resolver == null) {
      return bearerToken;
    }

    try {
      final resolvedToken = await resolver(
        rejectedAccessToken: bearerToken,
        forceRefresh: forceRefresh,
      );
      final normalizedResolvedToken = _normalizeBearerToken(resolvedToken);
      if (normalizedResolvedToken == null) {
        throw const RadishApiClientException(
          '登录会话已失效，请重新登录。',
          statusCode: HttpStatus.unauthorized,
          code: 'session_required',
        );
      }
      return normalizedResolvedToken;
    } on RadishApiClientException {
      rethrow;
    } catch (_) {
      throw const RadishApiClientException(
        '登录会话刷新失败，请稍后重试。',
        statusCode: HttpStatus.unauthorized,
        code: 'session_refresh_failed',
      );
    }
  }

  String? _normalizeBearerToken(String? bearerToken) {
    final normalized = bearerToken?.trim();
    return normalized == null || normalized.isEmpty ? null : normalized;
  }

  int? _readInt(Object? value) {
    if (value is int) {
      return value;
    }

    return int.tryParse(value?.toString() ?? '');
  }

  bool? _readBool(Object? value) {
    if (value is bool) {
      return value;
    }

    final text = value?.toString().trim().toLowerCase();
    if (text == null || text.isEmpty) {
      return null;
    }

    if (text == 'true' || text == '1') {
      return true;
    }

    if (text == 'false' || text == '0') {
      return false;
    }

    return null;
  }

  String? _readString(Object? value) {
    if (value == null) {
      return null;
    }

    final text = value.toString().trim();
    return text.isEmpty ? null : text;
  }

  Object? _readEnvelopeValue(
    Map<String, Object?> envelope,
    List<String> keys,
  ) {
    for (final key in keys) {
      if (envelope.containsKey(key)) {
        return envelope[key];
      }
    }

    return null;
  }

  bool _isHttpSuccess(int statusCode) {
    return statusCode >= 200 && statusCode < 300;
  }

  String _buildHttpFailureMessage({
    required int statusCode,
    required String path,
    String? fallbackMessage,
  }) {
    final normalizedFallback = fallbackMessage?.trim();
    if (normalizedFallback != null && normalizedFallback.isNotEmpty) {
      return normalizedFallback;
    }

    return switch (statusCode) {
      401 => '登录已失效，请重新登录：$path',
      403 => '当前账号没有访问权限：$path',
      404 => '接口不存在或资源不可用：$path',
      >= 500 => '服务暂时不可用，状态码 $statusCode：$path',
      _ => '请求失败，状态码 $statusCode：$path',
    };
  }
}
