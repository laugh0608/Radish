import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../core/auth/session_store.dart';
import '../core/network/native_instance_discovery.dart';
import '../core/storage/string_preference_store.dart';
import '../features/docs/data/docs_follow_up_store.dart';
import '../features/forum/data/forum_follow_up_store.dart';

/// 每段游客会话独占内存。账户切换时整体更换存储对象，异步读改写不能跨区。
final class InstanceFollowUps {
  InstanceFollowUps(this._preferences);

  final StringPreferenceStore _preferences;
  ForumFollowUpStore _forum = InMemoryForumFollowUpStore();
  DocsFollowUpStore _docs = InMemoryDocsFollowUpStore();
  _AccountPreferences? _account;

  ForumFollowUpStore get forum => _forum;
  DocsFollowUpStore get docs => _docs;

  /// 返回是否离开了一个已登录账户，用于关闭其仍在显示的页面。
  bool bind(AuthSession? session) {
    final instance = session?.instance;
    final userId = session?.userId;
    final previous = _account;
    if (instance == null || userId == null || userId.trim().isEmpty) {
      if (previous == null) return false;
      previous.retire();
      _account = null;
      _forum = InMemoryForumFollowUpStore();
      _docs = InMemoryDocsFollowUpStore();
      return true;
    }
    if (previous?.instance == instance && previous?.userId == userId) {
      return false;
    }

    previous?.retire();
    final account = _AccountPreferences(_preferences, instance, userId);
    _account = account;
    _forum = PersistentForumFollowUpStore(preferences: account);
    _docs = PersistentDocsFollowUpStore(preferences: account);
    return previous != null;
  }
}

final class _AccountPreferences implements StringPreferenceStore {
  _AccountPreferences(this._store, this.instance, this.userId);

  final StringPreferenceStore _store;
  final ServerIdentity instance;
  final String userId;
  bool _active = true;

  // 固定顺序编码，避免标识中的分隔符冲突，也不把明文账户拼入偏好键。
  late final _partition = sha256.convert(utf8.encode(jsonEncode([
    instance.origin,
    instance.instanceId,
    instance.issuer,
    userId,
  ])));
  String _key(String key) => 'radish.follow_up.v2.$_partition.$key';

  void retire() => _active = false;

  @override
  Future<bool> containsKey(String key) async =>
      _active && await _store.containsKey(_key(key)) && _active;

  @override
  Future<String?> read(String key) async {
    if (!_active) return null;
    final value = await _store.read(_key(key));
    return _active ? value : null;
  }

  @override
  Future<void> write(String key, String value) async {
    if (_active) await _store.write(_key(key), value);
  }

  @override
  Future<void> delete(String key) async {
    if (_active) await _store.delete(_key(key));
  }
}
