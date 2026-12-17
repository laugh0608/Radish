import 'dart:io';

import '../core/auth/native_auth_gateway.dart';
import '../core/auth/session_store.dart';
import '../core/platform/app_lifecycle_gateway.dart';
import '../core/storage/android_legacy_persistence_migrator.dart';
import '../core/storage/secure_value_store.dart';
import '../core/storage/string_preference_store.dart';
import '../features/docs/data/docs_follow_up_store.dart';
import '../features/forum/data/forum_follow_up_store.dart';
import 'instance_follow_ups.dart';

enum ServerSelectionMode { disabled, saveOnly, switching }

enum RadishPlatformKind {
  android(ServerSelectionMode.saveOnly),
  ios(ServerSelectionMode.disabled),
  macos(ServerSelectionMode.switching),
  unsupported(ServerSelectionMode.disabled);

  const RadishPlatformKind(this.serverSelection);

  final ServerSelectionMode serverSelection;
  bool get bindsInstance => serverSelection == ServerSelectionMode.switching;

  static RadishPlatformKind current() {
    if (Platform.isAndroid) {
      return RadishPlatformKind.android;
    }
    if (Platform.isIOS) {
      return RadishPlatformKind.ios;
    }
    if (Platform.isMacOS) {
      return RadishPlatformKind.macos;
    }
    return RadishPlatformKind.unsupported;
  }
}

class RadishPlatformServices {
  RadishPlatformServices._({
    required this.platform,
    this.instanceFollowUps,
    required this.sessionStore,
    required this.authGateway,
    required ForumFollowUpStore followUpStore,
    required DocsFollowUpStore docsFollowUpStore,
    required this.appLifecycleGateway,
    required Future<void> Function() initialize,
  })  : _followUpStore = followUpStore,
        _docsFollowUpStore = docsFollowUpStore,
        _initialize = initialize;

  factory RadishPlatformServices.forPlatform(
    RadishPlatformKind platform, {
    SecureValueStore? secureValues,
    StringPreferenceStore? preferences,
    LegacyAndroidPersistenceGateway? legacyAndroidGateway,
  }) {
    if (platform == RadishPlatformKind.unsupported) {
      return RadishPlatformServices._(
        platform: platform,
        sessionStore: InMemorySessionStore(),
        authGateway: InMemoryNativeAuthGateway(),
        followUpStore: InMemoryForumFollowUpStore(),
        docsFollowUpStore: InMemoryDocsFollowUpStore(),
        appLifecycleGateway: const EmptyAppLifecycleGateway(),
        initialize: _noInitialization,
      );
    }

    final secureValueStore = secureValues ?? FlutterSecureValueStore();
    final preferenceStore =
        preferences ?? SharedPreferencesStringPreferenceStore();
    final sessionStore = SecureSessionStore(
      secureValues: secureValueStore,
      instanceBound: platform.bindsInstance,
    );
    final authorizationAttemptStore = SecureAuthorizationAttemptStore(
      secureValues: secureValueStore,
      instanceBound: platform.bindsInstance,
    );
    final instanceFollowUps =
        platform.bindsInstance ? InstanceFollowUps(preferenceStore) : null;
    final followUpStore = PersistentForumFollowUpStore(
      preferences: preferenceStore,
    );
    final docsFollowUpStore = PersistentDocsFollowUpStore(
      preferences: preferenceStore,
    );

    final Future<void> Function() initialize;
    // 旧数据没有可验证的实例归属，不能把旧迁移器接到 v2 存储。
    if (platform == RadishPlatformKind.android && !platform.bindsInstance) {
      final migrator = AndroidLegacyPersistenceMigrator(
        sessionStore: sessionStore,
        authorizationAttemptStore: authorizationAttemptStore,
        forumStore: followUpStore,
        docsStore: docsFollowUpStore,
        preferences: preferenceStore,
        legacyGateway: legacyAndroidGateway ??
            MethodChannelLegacyAndroidPersistenceGateway(),
      );
      initialize = migrator.migrate;
    } else {
      initialize = _noInitialization;
    }

    return RadishPlatformServices._(
      platform: platform,
      sessionStore: sessionStore,
      instanceFollowUps: instanceFollowUps,
      authGateway: PlatformNativeAuthGateway(
        authorizationAttemptStore: authorizationAttemptStore,
      ),
      followUpStore: followUpStore,
      docsFollowUpStore: docsFollowUpStore,
      appLifecycleGateway: platform == RadishPlatformKind.android
          ? PlatformAppLifecycleGateway()
          : const EmptyAppLifecycleGateway(),
      initialize: initialize,
    );
  }

  final RadishPlatformKind platform;
  final SessionStore sessionStore;
  final InstanceFollowUps? instanceFollowUps;
  final NativeAuthGateway authGateway;
  final ForumFollowUpStore _followUpStore;
  final DocsFollowUpStore _docsFollowUpStore;
  ForumFollowUpStore get followUpStore =>
      instanceFollowUps?.forum ?? _followUpStore;
  DocsFollowUpStore get docsFollowUpStore =>
      instanceFollowUps?.docs ?? _docsFollowUpStore;
  final AppLifecycleGateway appLifecycleGateway;
  final Future<void> Function() _initialize;

  Future<void> initialize() {
    return _initialize();
  }

  static Future<void> _noInitialization() async {}
}
