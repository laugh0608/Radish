import 'dart:convert';
import 'dart:io';

import '../config/app_environment.dart';
import 'auth_token_codec.dart';
import 'session_store.dart';

class AuthorizationCodeExchangeException implements Exception {
  const AuthorizationCodeExchangeException(this.message);

  final String message;

  @override
  String toString() => 'AuthorizationCodeExchangeException(message: $message)';
}

abstract class AuthorizationCodeExchangeService {
  Future<AuthSession> redeemAuthorizationCode({
    required String code,
    required String redirectUri,
    required String codeVerifier,
  });
}

class HttpAuthorizationCodeExchangeService
    implements AuthorizationCodeExchangeService {
  const HttpAuthorizationCodeExchangeService({
    required this.environment,
    this.instanceBound = false,
  });

  final AppEnvironment environment;
  final bool instanceBound;

  @override
  Future<AuthSession> redeemAuthorizationCode({
    required String code,
    required String redirectUri,
    required String codeVerifier,
  }) async {
    final client = HttpClient();
    if (!instanceBound && environment.allowLocalDevelopmentCertificates) {
      client.badCertificateCallback = (certificate, host, port) {
        return environment.allowsBadCertificate(host, port);
      };
    }

    try {
      final uri = Uri.parse('${environment.authBaseUrl}/connect/token');
      final request = await client.postUrl(uri);
      if (instanceBound) request.followRedirects = false;
      request.headers.set(
        HttpHeaders.contentTypeHeader,
        'application/x-www-form-urlencoded',
      );

      final body = Uri(
        queryParameters: {
          'grant_type': 'authorization_code',
          'client_id': environment.oidcClientId,
          'code': code,
          'redirect_uri': redirectUri,
          'code_verifier': codeVerifier,
        },
      ).query;
      request.write(body);

      final response = await request.close();
      final responseBody = await response.transform(utf8.decoder).join();

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw AuthorizationCodeExchangeException(
          '登录授权码换取会话失败（状态码 ${response.statusCode}）。',
        );
      }

      final payload =
          responseBody.isEmpty ? <String, Object?>{} : jsonDecode(responseBody);

      if (payload is! Map) {
        throw const AuthorizationCodeExchangeException(
          '登录授权码响应内容无效。',
        );
      }

      final accessToken = payload['access_token']?.toString();
      final refreshToken = payload['refresh_token']?.toString();
      if (accessToken == null || accessToken.isEmpty) {
        throw const AuthorizationCodeExchangeException(
          '登录授权码响应缺少 access_token。',
        );
      }
      if (refreshToken == null || refreshToken.isEmpty) {
        throw const AuthorizationCodeExchangeException(
          '登录授权码响应缺少 refresh_token。',
        );
      }

      final decoded = decodeAccessToken(accessToken);
      if (decoded == null) {
        throw const AuthorizationCodeExchangeException(
          '无法解析登录返回的 access token。',
        );
      }

      return AuthSession(
        accessToken: accessToken,
        refreshToken: refreshToken,
        userId: decoded.userId,
        expiresAt: decoded.expiresAt,
      );
    } on SocketException {
      throw const AuthorizationCodeExchangeException(
        '网络连接失败，暂时无法完成登录。',
      );
    } on FormatException {
      throw const AuthorizationCodeExchangeException(
        '登录授权码响应内容无效。',
      );
    } finally {
      client.close(force: true);
    }
  }
}
