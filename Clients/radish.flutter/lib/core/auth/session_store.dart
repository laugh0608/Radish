import 'dart:async';
import 'dart:convert';

import '../network/native_instance_discovery.dart';
import '../storage/secure_value_store.dart';

class AuthSession {
  const AuthSession({
    required this.accessToken,
    required this.refreshToken,
    required this.userId,
    required this.expiresAt,
    this.instance,
  });

  final String accessToken;
  final String refreshToken;
  final String userId;
  final DateTime expiresAt;
  final ServerIdentity? instance;

  bool get isExpired => !expiresAt.isAfter(DateTime.now().toUtc());

  Map<String, Object?> toJson() {
    return {
      'accessToken': accessToken,
      'refreshToken': refreshToken,
      'userId': userId,
      'expiresAt': expiresAt.toUtc().toIso8601String(),
      if (instance != null) 'instance': instance!.toJson(),
    };
  }

  static AuthSession? fromJson(Object? json, {bool instanceBound = false}) {
    if (json is! Map) {
      return null;
    }

    final instance =
        instanceBound ? ServerIdentityJson.fromJson(json['instance']) : null;
    if (instanceBound &&
        (instance == null ||
            json['userId'] is! String ||
            json['accessToken'] is! String ||
            json['refreshToken'] is! String ||
            json['expiresAt'] is! String)) {
      return null;
    }
    final accessToken = json['accessToken']?.toString();
    final refreshToken = json['refreshToken']?.toString();
    final userId = json['userId']?.toString();
    final expiresAtValue = json['expiresAt']?.toString();
    final expiresAt = DateTime.tryParse(expiresAtValue ?? '')?.toUtc();

    if (accessToken == null ||
        accessToken.isEmpty ||
        refreshToken == null ||
        refreshToken.isEmpty ||
        userId == null ||
        userId.isEmpty ||
        expiresAt == null) {
      return null;
    }

    return AuthSession(
      accessToken: accessToken,
      refreshToken: refreshToken,
      userId: userId,
      expiresAt: expiresAt,
      instance: instance,
    );
  }

  AuthSession copyWith({
    String? accessToken,
    String? refreshToken,
    String? userId,
    DateTime? expiresAt,
    ServerIdentity? instance,
  }) {
    return AuthSession(
      accessToken: accessToken ?? this.accessToken,
      refreshToken: refreshToken ?? this.refreshToken,
      userId: userId ?? this.userId,
      expiresAt: expiresAt ?? this.expiresAt,
      instance: instance ?? this.instance,
    );
  }
}

abstract class SessionStore {
  Future<AuthSession?> read();

  Future<void> write(AuthSession session);

  Future<void> clear();
}

class InMemorySessionStore implements SessionStore {
  InMemorySessionStore({
    AuthSession? initialSession,
  }) : _session = initialSession;

  AuthSession? _session;

  @override
  Future<void> clear() async {
    _session = null;
  }

  @override
  Future<AuthSession?> read() async {
    return _session;
  }

  @override
  Future<void> write(AuthSession session) async {
    _session = session;
  }
}

class SecureSessionStore implements SessionStore {
  SecureSessionStore({
    required SecureValueStore secureValues,
    this.instanceBound = false,
  }) : _secureValues = secureValues;

  static const storageKey = 'radish.auth.session.v1';
  static const boundStorageKey = 'radish.auth.session.v2';

  final SecureValueStore _secureValues;
  final bool instanceBound;
  String get _key => instanceBound ? boundStorageKey : storageKey;

  @override
  Future<void> clear() async {
    await _secureValues.delete(_key);
  }

  @override
  Future<AuthSession?> read() async {
    final rawJson = await _secureValues.read(_key);
    if (rawJson == null || rawJson.isEmpty) {
      return null;
    }

    final session =
        AuthSession.fromJson(jsonDecode(rawJson), instanceBound: instanceBound);
    if (instanceBound && session == null) {
      throw const FormatException('无效的实例会话');
    }
    return session;
  }

  @override
  Future<void> write(AuthSession session) async {
    if (instanceBound && session.instance == null) {
      throw StateError('缺少会话的实例归属');
    }
    await _secureValues.write(
      _key,
      jsonEncode(session.toJson()),
    );
  }
}
