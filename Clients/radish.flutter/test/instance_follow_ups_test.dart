import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:radish_flutter/app/instance_follow_ups.dart';
import 'package:radish_flutter/core/auth/session_store.dart';
import 'package:radish_flutter/core/network/native_instance_discovery.dart';
import 'package:radish_flutter/core/storage/string_preference_store.dart';
import 'package:radish_flutter/features/docs/data/docs_follow_up_store.dart';
import 'package:radish_flutter/features/docs/data/docs_models.dart';
import 'package:radish_flutter/features/forum/data/forum_follow_up_store.dart';
import 'package:radish_flutter/features/forum/data/forum_models.dart';

const _first = (
  origin: 'https://one.radishx.com',
  instanceId: 'bf61488b-c1d6-4397-a7ec-c62990b69b17',
  issuer: 'https://one.radishx.com/',
);
const _replaced = (
  origin: 'https://one.radishx.com',
  instanceId: '2916ac45-4d16-4106-a2a0-993676725b4f',
  issuer: 'https://one.radishx.com/',
);
const _moved = (
  origin: 'https://two.radishx.com',
  instanceId: 'bf61488b-c1d6-4397-a7ec-c62990b69b17',
  issuer: 'https://two.radishx.com/',
);

AuthSession _session(
        {ServerIdentity? instance = _first, String user = 'user-42'}) =>
    AuthSession(
        instance: instance,
        userId: user,
        accessToken: 'test-access',
        refreshToken: 'test-refresh',
        expiresAt: DateTime.utc(2030));

class _DelayedPreferences extends InMemoryStringPreferenceStore {
  Completer<void>? pause;
  final keys = <String>[];

  @override
  Future<String?> read(String key) async {
    final value = await super.read(key);
    await pause?.future;
    return value;
  }

  @override
  Future<void> write(String key, String value) {
    keys.add(key);
    return super.write(key, value);
  }
}

Future<void> _write(InstanceFollowUps scope, String label) async {
  await scope.forum.writeRecentBrowseHandoff(ForumDetailHandoffTarget(
      postId: '9223372036854775806', initialTitle: 'forum-$label'));
  await scope.docs.writeRecentDocumentTarget(
      DocsDetailHandoffTarget(slug: 'shared', initialTitle: 'docs-$label'));
  await scope.forum.writeRecentProfileUserId('profile-$label');
}

Future<void> _expectHistory(InstanceFollowUps scope, String? label) async {
  expect((await scope.forum.readRecentBrowseHandoff())?.initialTitle,
      label == null ? null : 'forum-$label');
  expect((await scope.docs.readRecentDocumentTarget())?.initialTitle,
      label == null ? null : 'docs-$label');
  expect(await scope.forum.readRecentProfileUserId(),
      label == null ? null : 'profile-$label');
}

void main() {
  test(
      'guest visits are ephemeral and unbound history and return keys are untouched',
      () async {
    final preferences = _DelayedPreferences();
    final legacy = PersistentForumFollowUpStore(preferences: preferences);
    final docs = PersistentDocsFollowUpStore(preferences: preferences);
    await legacy.writeRecentBrowseHandoff(
        const ForumDetailHandoffTarget(postId: 'old'));
    await legacy.writeRecentProfileUserId('old-profile');
    await legacy
        .writePendingPostLoginTarget(const ShellPostLoginTarget(tabIndex: 4));
    await docs.writeRecentDocumentTarget(
        const DocsDetailHandoffTarget(slug: 'old-doc'));
    preferences.keys.clear();

    final scope = InstanceFollowUps(preferences);
    await _expectHistory(scope, null);
    await _write(scope, 'guest');
    await _expectHistory(scope, 'guest');
    expect(preferences.keys, isEmpty);
    await _expectHistory(InstanceFollowUps(preferences), null);

    scope.bind(_session());
    await _expectHistory(scope, null);
    expect(await scope.forum.readPendingPostLoginTarget(), isNull);
    await _write(scope, 'account');
    expect(preferences.keys, hasLength(3));
    for (final key in preferences.keys) {
      expect(key, startsWith('radish.follow_up.v2.'));
      expect(key, isNot(contains('user-42')));
      expect(key, isNot(contains(_first.origin)));
      expect(key, isNot(contains('test-access')));
    }

    scope.bind(null);
    await _expectHistory(scope, null);
    expect((await legacy.readRecentBrowseHandoff())?.postId, 'old');
    expect(await legacy.readRecentProfileUserId(), 'old-profile');
    expect((await legacy.readPendingPostLoginTarget())?.tabIndex, 4);
    expect((await docs.readRecentDocumentTarget())?.slug, 'old-doc');
  });

  test(
      'same subject, object IDs and slugs do not cross origins, UUIDs or accounts',
      () async {
    final preferences = _DelayedPreferences();
    final scope = InstanceFollowUps(preferences);
    final owners = [
      _session(),
      _session(instance: _replaced),
      _session(instance: _moved),
      _session(user: 'user-43'),
    ];
    for (final (i, owner) in owners.indexed) {
      scope.bind(owner);
      await _expectHistory(scope, null);
      await _write(scope, 'owner-$i');
    }
    for (final (i, owner) in owners.indexed) {
      final restarted = InstanceFollowUps(preferences)..bind(owner);
      await _expectHistory(restarted, 'owner-$i');
      final original = restarted.forum;
      expect(restarted.bind(owner.copyWith(accessToken: 'rotated')), isFalse);
      expect(restarted.forum, same(original));
      await _expectHistory(restarted, 'owner-$i');
    }
    scope.bind(_session(instance: null));
    await _expectHistory(scope, null);
    await _write(scope, 'anonymous');
    expect(preferences.keys, hasLength(12));
  });

  test(
      'delayed reads and writes from A cannot overwrite B or the next A session',
      () async {
    final preferences = _DelayedPreferences();
    final scope = InstanceFollowUps(preferences)..bind(_session());
    await _write(scope, 'a');
    final oldForum = scope.forum;
    final oldDocs = scope.docs;
    final pause = Completer<void>();
    preferences.pause = pause;
    final pendingRead = oldForum.readRecentProfileUserId();
    final pendingForum = oldForum.writeRecentBrowseHandoff(
        const ForumDetailHandoffTarget(postId: 'late'));
    final pendingDoc = oldDocs
        .writeRecentDocumentTarget(const DocsDetailHandoffTarget(slug: 'late'));

    scope.bind(_session(instance: _replaced));
    preferences.pause = null;
    await _write(scope, 'b');
    scope.bind(_session());
    await _write(scope, 'new-a');
    pause.complete();
    expect(await pendingRead, isNull);
    await Future.wait([pendingForum, pendingDoc]);
    await oldForum.clearRecentProfileUserId();
    await oldDocs.clearRecentDocumentTarget();
    await _expectHistory(scope, 'new-a');
    scope.bind(_session(instance: _replaced));
    await _expectHistory(scope, 'b');
    expect(preferences.keys, hasLength(9));
  });
}
