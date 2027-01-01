import 'dart:convert';

import 'package:flutter/services.dart';

import '../network/native_instance_discovery.dart';
import '../storage/secure_value_store.dart';

enum NativeAuthCallbackType {
  login,
  logout,
}

class NativeAuthCallbackPayload {
  const NativeAuthCallbackPayload({
    required this.type,
    this.code,
    this.state,
    this.issuer,
    this.error,
    this.errorDescription,
  });

  final NativeAuthCallbackType type;
  final String? code;
  final String? state;
  final String? issuer;
  final String? error;
  final String? errorDescription;

  static NativeAuthCallbackPayload? fromJson(Object? json) {
    if (json is! Map) {
      return null;
    }

    final typeValue = json['type']?.toString();
    final type = switch (typeValue) {
      'login' => NativeAuthCallbackType.login,
      'logout' => NativeAuthCallbackType.logout,
      _ => null,
    };
    if (type == null) {
      return null;
    }

    return NativeAuthCallbackPayload(
      type: type,
      code: json['code']?.toString(),
      state: json['state'] is String ? json['state'] as String : null,
      issuer: json['iss'] is String ? json['iss'] as String : null,
      error: json['error']?.toString(),
      errorDescription: json['errorDescription']?.toString(),
    );
  }
}

class NativeOidcAuthorizationAttempt {
  const NativeOidcAuthorizationAttempt({
    required this.state,
    required this.codeVerifier,
    required this.redirectUri,
    required this.startedAt,
    this.instance,
    this.returnContext,
  });

  final String state;
  final String codeVerifier;
  final String redirectUri;
  final DateTime startedAt;
  final ServerIdentity? instance;
  // 由壳层解释，只随本次授权尝试保存在本机，不发送到 OIDC 端点。
  final Map<String, Object?>? returnContext;

  Map<String, Object?> toJson() {
    return {
      'state': state,
      'codeVerifier': codeVerifier,
      'redirectUri': redirectUri,
      'startedAt': startedAt.toUtc().toIso8601String(),
      if (instance != null) 'instance': instance!.toJson(),
      if (instance != null && returnContext != null)
        'returnContext': returnContext,
    };
  }

  static NativeOidcAuthorizationAttempt? fromJson(Object? json,
      {bool instanceBound = false}) {
    if (json is! Map) {
      return null;
    }

    final instance =
        instanceBound ? ServerIdentityJson.fromJson(json['instance']) : null;
    if (instanceBound &&
        (instance == null ||
            json['state'] is! String ||
            json['codeVerifier'] is! String ||
            json['redirectUri'] is! String ||
            json['startedAt'] is! String)) {
      return null;
    }
    final state = json['state']?.toString().trim();
    final codeVerifier = json['codeVerifier']?.toString().trim();
    final redirectUri = json['redirectUri']?.toString().trim();
    final startedAt =
        DateTime.tryParse(json['startedAt']?.toString() ?? '')?.toUtc();
    if (state == null ||
        state.isEmpty ||
        codeVerifier == null ||
        codeVerifier.length < 43 ||
        redirectUri == null ||
        redirectUri.isEmpty ||
        startedAt == null) {
      return null;
    }

    if (instanceBound &&
        (state != json['state'] ||
            codeVerifier != json['codeVerifier'] ||
            redirectUri != json['redirectUri'])) {
      return null;
    }
    return NativeOidcAuthorizationAttempt(
      state: state,
      codeVerifier: codeVerifier,
      redirectUri: redirectUri,
      startedAt: startedAt,
      instance: instance,
      returnContext:
          instanceBound && json['returnContext'] is Map<String, dynamic>
              ? json['returnContext'] as Map<String, dynamic>
              : null,
    );
  }
}

abstract interface class AuthorizationAttemptStore {
  Future<NativeOidcAuthorizationAttempt?> read();

  Future<void> write(NativeOidcAuthorizationAttempt attempt);

  Future<NativeOidcAuthorizationAttempt?> take();

  Future<void> clear();
}

class SecureAuthorizationAttemptStore implements AuthorizationAttemptStore {
  SecureAuthorizationAttemptStore({
    required SecureValueStore secureValues,
    this.instanceBound = false,
  }) : _secureValues = secureValues;

  static const storageKey = 'radish.auth.oidc_attempt.v1';
  static const boundStorageKey = 'radish.auth.oidc_attempt.v2';

  final SecureValueStore _secureValues;
  final bool instanceBound;
  String get _key => instanceBound ? boundStorageKey : storageKey;

  @override
  Future<void> clear() async {
    if (await _secureValues.read(_key) == null) {
      return;
    }

    await _secureValues.delete(_key);
  }

  @override
  Future<NativeOidcAuthorizationAttempt?> read() async {
    final payload = await _secureValues.read(_key);
    if (payload == null || payload.trim().isEmpty) {
      return null;
    }

    return NativeOidcAuthorizationAttempt.fromJson(jsonDecode(payload),
        instanceBound: instanceBound);
  }

  @override
  Future<NativeOidcAuthorizationAttempt?> take() async {
    final attempt = await read();
    await clear();
    return attempt;
  }

  @override
  Future<void> write(NativeOidcAuthorizationAttempt attempt) {
    if (instanceBound && attempt.instance == null) {
      throw StateError('缺少登录尝试的实例归属');
    }
    return _secureValues.write(
      _key,
      jsonEncode(attempt.toJson()),
    );
  }
}

abstract class NativeAuthGateway {
  Future<void> openAuthorizeUrl(Uri authorizeUri);

  Future<void> openLogoutUrl(Uri logoutUri);

  Future<NativeAuthCallbackPayload?> takePendingCallback();

  Future<void> writeAuthorizationAttempt(
      NativeOidcAuthorizationAttempt attempt);

  Future<NativeOidcAuthorizationAttempt?> readAuthorizationAttempt();

  Future<NativeOidcAuthorizationAttempt?> takeAuthorizationAttempt();

  Future<void> clearAuthorizationAttempt();
}

class InMemoryNativeAuthGateway implements NativeAuthGateway {
  InMemoryNativeAuthGateway({
    NativeAuthCallbackPayload? initialPendingCallback,
    NativeOidcAuthorizationAttempt? initialAuthorizationAttempt,
  })  : _pendingCallback = initialPendingCallback,
        _authorizationAttempt = initialAuthorizationAttempt;

  NativeAuthCallbackPayload? _pendingCallback;
  NativeOidcAuthorizationAttempt? _authorizationAttempt;
  Uri? lastAuthorizeUri;
  Uri? lastLogoutUri;

  void setPendingCallback(NativeAuthCallbackPayload? callback) {
    _pendingCallback = callback;
  }

  @override
  Future<void> openAuthorizeUrl(Uri authorizeUri) async {
    lastAuthorizeUri = authorizeUri;
  }

  @override
  Future<void> openLogoutUrl(Uri logoutUri) async {
    lastLogoutUri = logoutUri;
  }

  @override
  Future<NativeAuthCallbackPayload?> takePendingCallback() async {
    final callback = _pendingCallback;
    _pendingCallback = null;
    return callback;
  }

  @override
  Future<void> writeAuthorizationAttempt(
      NativeOidcAuthorizationAttempt attempt) async {
    _authorizationAttempt = attempt;
  }

  @override
  Future<NativeOidcAuthorizationAttempt?> readAuthorizationAttempt() async =>
      _authorizationAttempt;

  @override
  Future<NativeOidcAuthorizationAttempt?> takeAuthorizationAttempt() async {
    final attempt = _authorizationAttempt;
    _authorizationAttempt = null;
    return attempt;
  }

  @override
  Future<void> clearAuthorizationAttempt() async {
    _authorizationAttempt = null;
  }
}

class PlatformNativeAuthGateway implements NativeAuthGateway {
  PlatformNativeAuthGateway({
    MethodChannel? channel,
    required AuthorizationAttemptStore authorizationAttemptStore,
  })  : _channel = channel ?? _platformChannel,
        _authorizationAttemptStore = authorizationAttemptStore;

  static const _platformChannel = MethodChannel('radish.flutter/native_auth');

  static void Function()? _callbackHandler;

  static void setCallbackHandler(void Function() onAvailable) {
    _callbackHandler = onAvailable;
    _platformChannel.setMethodCallHandler((call) async {
      if (call.method != 'callbackAvailable') throw MissingPluginException();
      onAvailable();
    });
  }

  static void removeCallbackHandler(void Function() onAvailable) {
    // 同一帧内可以先装配新的宿主，再销毁旧宿主。
    if (_callbackHandler != onAvailable) return;
    _callbackHandler = null;
    _platformChannel.setMethodCallHandler(null);
  }

  final MethodChannel _channel;
  final AuthorizationAttemptStore _authorizationAttemptStore;

  @override
  Future<void> openAuthorizeUrl(Uri authorizeUri) async {
    await _channel.invokeMethod<void>(
      'openAuthorizeUrl',
      authorizeUri.toString(),
    );
  }

  @override
  Future<void> openLogoutUrl(Uri logoutUri) async {
    await _channel.invokeMethod<void>(
      'openLogoutUrl',
      logoutUri.toString(),
    );
  }

  @override
  Future<NativeAuthCallbackPayload?> takePendingCallback() async {
    final payload = await _channel.invokeMethod<String>('takePendingCallback');
    if (payload == null || payload.trim().isEmpty) {
      return null;
    }

    return NativeAuthCallbackPayload.fromJson(jsonDecode(payload));
  }

  @override
  Future<void> writeAuthorizationAttempt(
      NativeOidcAuthorizationAttempt attempt) async {
    await _authorizationAttemptStore.write(attempt);
  }

  @override
  Future<NativeOidcAuthorizationAttempt?> readAuthorizationAttempt() =>
      _authorizationAttemptStore.read();

  @override
  Future<NativeOidcAuthorizationAttempt?> takeAuthorizationAttempt() async {
    return _authorizationAttemptStore.take();
  }

  @override
  Future<void> clearAuthorizationAttempt() async {
    await _authorizationAttemptStore.clear();
  }
}
