import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../core/network/native_instance_discovery.dart';
import '../../core/storage/string_preference_store.dart';

typedef ServerIdentity = ({String origin, String instanceId, String issuer});

enum ServerSelectionStatus {
  reading,
  readFailed,
  idle,
  checking,
  checkFailed,
  verified,
  awaitingConfirmation,
  saving,
  saveFailed,
}

/// 只管理一个待接入的自部署站点。保存记录不会切换当前登录或业务请求。
final class ServerSelectionController extends ChangeNotifier {
  ServerSelectionController({
    required NativeInstanceDiscovery discovery,
    required StringPreferenceStore preferences,
  })  : _discovery = discovery,
        _preferences = preferences;

  static const storageKey = 'radish.native.saved_server.v1';
  final NativeInstanceDiscovery _discovery;
  final StringPreferenceStore _preferences;
  ServerSelectionStatus _status = ServerSelectionStatus.idle;
  ServerIdentity? _saved;
  ServerIdentity? _candidate;
  InstanceDiscoveryFailure? _failure;
  bool _damaged = false;
  bool _loaded = false;
  int _revision = 0;

  ServerSelectionStatus get status => _status;
  ServerIdentity? get saved => _saved;
  ServerIdentity? get candidate => _candidate;
  InstanceDiscoveryFailure? get failure => _failure;
  bool get damaged => _damaged;
  String get currentServer => _discovery.environment.gatewayBaseUrl;
  bool get locked =>
      _status == ServerSelectionStatus.reading ||
      _status == ServerSelectionStatus.readFailed ||
      _status == ServerSelectionStatus.saving;

  void _setStatus(ServerSelectionStatus status) {
    _status = status;
    notifyListeners();
  }

  Future<void> restore() async {
    if (_loaded || _status == ServerSelectionStatus.reading) return;
    final revision = ++_revision;
    _setStatus(ServerSelectionStatus.reading);
    String? value;
    try {
      value = await _preferences.read(storageKey);
    } on TypeError {
      // SharedPreferences 在键对应的值不是字符串时抛出 TypeError。
      if (revision != _revision) return;
      _loaded = true;
      _damaged = true;
      _setStatus(ServerSelectionStatus.idle);
      return;
    } on Exception {
      if (revision == _revision) _setStatus(ServerSelectionStatus.readFailed);
      return;
    }
    if (revision != _revision) return;
    _loaded = true;
    if (value != null) {
      _saved = _decode(value);
      _damaged = _saved == null;
    }
    if (_saved == null) {
      _setStatus(ServerSelectionStatus.idle);
      return;
    }
    await _checkAddress(_saved!.origin);
  }

  ServerIdentity? _decode(String value) {
    try {
      final data = jsonDecode(value);
      if (data is! Map<String, dynamic>) return null;
      final origin = data['origin'];
      final instanceId = data['instanceId'];
      final issuer = data['issuer'];
      if (origin is! String ||
          instanceId is! String ||
          issuer is! String ||
          !NativeInstanceDiscovery.isValidInstanceId(instanceId)) {
        return null;
      }
      final gateway = _discovery.parseGateway(origin);
      if (origin != gateway.origin || issuer != gateway.toString()) return null;
      return (origin: origin, instanceId: instanceId, issuer: issuer);
    } on FormatException {
      return null;
    } on InstanceDiscoveryFailure {
      return null;
    }
  }

  void discardCandidate() {
    if (locked) return;
    ++_revision;
    _candidate = null;
    _failure = null;
    _setStatus(ServerSelectionStatus.idle);
  }

  Future<void> verify(String address) async {
    if (locked || !_loaded) return;
    await _checkAddress(address);
  }

  Future<void> _checkAddress(String address) async {
    final revision = ++_revision;
    _candidate = null;
    _failure = null;
    _setStatus(ServerSelectionStatus.checking);
    try {
      final result = await _discovery.discover(address.trim());
      if (revision != _revision) return;
      final identity = (
        origin: result.gateway.origin,
        instanceId: result.instanceId,
        issuer: result.issuer,
      );
      if (_saved == identity) {
        _setStatus(ServerSelectionStatus.verified);
      } else {
        _candidate = identity;
        _setStatus(ServerSelectionStatus.awaitingConfirmation);
      }
    } on InstanceDiscoveryFailure catch (error) {
      if (revision != _revision) return;
      _failure = error;
      _setStatus(ServerSelectionStatus.checkFailed);
    }
  }

  Future<void> save() async {
    final next = _candidate;
    if (locked || next == null) return;
    final revision = ++_revision;
    _setStatus(ServerSelectionStatus.saving);
    try {
      await _preferences.write(
          storageKey,
          jsonEncode({
            'origin': next.origin,
            'instanceId': next.instanceId,
            'issuer': next.issuer,
          }));
    } on Exception {
      if (revision == _revision) _setStatus(ServerSelectionStatus.saveFailed);
      return;
    }
    if (revision != _revision) return;
    _saved = next;
    _candidate = null;
    _damaged = false;
    _setStatus(ServerSelectionStatus.verified);
  }

  @override
  void dispose() {
    ++_revision;
    super.dispose();
  }
}
