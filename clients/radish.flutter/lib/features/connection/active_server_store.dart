import 'dart:convert';

import '../../core/config/app_environment.dart';
import '../../core/network/native_instance_discovery.dart';
import '../../core/storage/string_preference_store.dart';

enum ServerSwitchFailure implements Exception {
  unreadable,
  invalidRecord,
  identityChanged,
  stale,
  busy,
  credentials,
  saveFailed,
  uncertain,
}

/// 候选记录与正在使用的目标独立。只有首次启动没有启用记录时才使用构建配置。
final class ActiveServerStore {
  ActiveServerStore(this.buildEnvironment, this._preferences);

  static const storageKey = 'radish.native.active_server.v1';
  final AppEnvironment buildEnvironment;
  final StringPreferenceStore _preferences;
  ServerIdentity? _previous;
  ServerIdentity? get previous => _previous;

  Future<NativeInstanceDiscovery> restore() async {
    final discovery = NativeInstanceDiscovery(buildEnvironment);
    _previous = null;
    final String? raw;
    try {
      raw = await _preferences.read(storageKey);
    } on TypeError {
      throw ServerSwitchFailure.invalidRecord;
    } on Exception {
      throw ServerSwitchFailure.unreadable;
    }
    if (raw == null) return discovery;
    final server = discovery.decodeStoredIdentity(raw);
    if (server == null) throw ServerSwitchFailure.invalidRecord;
    _previous = server;
    return _verify(server);
  }

  Future<NativeInstanceDiscovery> _verify(ServerIdentity server) async {
    final verified =
        await NativeInstanceDiscovery(buildEnvironment).discover(server.origin);
    if (verified.identity != server) throw ServerSwitchFailure.identityChanged;
    final origin = verified.gateway.origin;
    return NativeInstanceDiscovery(
      AppEnvironment(
        name: buildEnvironment.name,
        apiBaseUrl: origin,
        authBaseUrl: origin,
        gatewayBaseUrl: origin,
        oidcClientId: buildEnvironment.oidcClientId,
        nativeOidcRedirectUri: buildEnvironment.nativeOidcRedirectUri,
        nativeOidcPostLogoutRedirectUri:
            buildEnvironment.nativeOidcPostLogoutRedirectUri,
        oidcScopes: buildEnvironment.oidcScopes,
      ),
      expected: verified.identity,
    );
  }

  Future<NativeInstanceDiscovery> activate(
    ServerIdentity target, {
    required Future<void> Function() clearPendingAuth,
  }) async {
    final verified = await _verify(target);
    // 来自浏览器的迟到结果在切回同一实例时也不得恢复旧登录。
    try {
      await clearPendingAuth();
    } on TypeError {
      throw ServerSwitchFailure.credentials;
    } on Exception {
      throw ServerSwitchFailure.credentials;
    }
    await _persist(verified, jsonEncode(target.toJson()));
    _previous = target;
    return verified;
  }

  Future<void> _persist(NativeInstanceDiscovery verified, String value) async {
    // 平台写入报错时也可能已经生效。以回读结果决定能否装配新实例。
    try {
      await _preferences.write(storageKey, value);
    } on TypeError {
      throw ServerSwitchFailure.uncertain;
    } on Exception {
      return _checkPersisted(verified, value);
    }
    await _checkPersisted(verified, value);
  }

  Future<void> _checkPersisted(
      NativeInstanceDiscovery verified, String value) async {
    final String? actual;
    try {
      actual = await _preferences.read(storageKey);
    } on TypeError {
      throw ServerSwitchFailure.uncertain;
    } on Exception {
      throw ServerSwitchFailure.uncertain;
    }
    if (actual == value) return;
    if (actual == null
        ? _previous == null
        : _previous != null &&
            verified.decodeStoredIdentity(actual) == _previous) {
      throw ServerSwitchFailure.saveFailed;
    }
    throw ServerSwitchFailure.uncertain;
  }
}
