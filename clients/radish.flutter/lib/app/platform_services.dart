import 'dart:io';

import '../core/auth/native_auth_gateway.dart';
import '../core/auth/session_store.dart';
import '../core/platform/app_lifecycle_gateway.dart';
import '../core/storage/secure_value_store.dart';
import '../core/storage/string_preference_store.dart';
import '../features/docs/data/docs_follow_up_store.dart';
import '../features/forum/data/forum_follow_up_store.dart';
import 'instance_follow_ups.dart';

enum ServerSelectionMode { disabled, saveOnly, switching }

enum RadishPlatformKind {
  android(ServerSelectionMode.switching),
  ios(ServerSelectionMode.disabled),
  macos(ServerSelectionMode.switching),
  unsupported(ServerSelectionMode.disabled);

  const RadishPlatformKind(this.serverSelection);

  final ServerSelectionMode serverSelection;
  bool get bindsInstance => this == android || this == macos;

  // 这里只决定是否主动联系未启用的候选。已启用的站点始终由 ActiveServerStore 复验。
  bool get verifyCandidateOnRestore => this == macos;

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
  })  : _followUpStore = followUpStore,
        _docsFollowUpStore = docsFollowUpStore;

  factory RadishPlatformServices.forPlatform(
    RadishPlatformKind platform, {
    SecureValueStore? secureValues,
    StringPreferenceStore? preferences,
  }) {
    if (platform == RadishPlatformKind.unsupported) {
      return RadishPlatformServices._(
        platform: platform,
        sessionStore: InMemorySessionStore(),
        authGateway: InMemoryNativeAuthGateway(),
        followUpStore: InMemoryForumFollowUpStore(),
        docsFollowUpStore: InMemoryDocsFollowUpStore(),
        appLifecycleGateway: const EmptyAppLifecycleGateway(),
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

    // 旧 Android 凭据与全局最近访问没有可验证的归属，启动时不再读取或迁移。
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
}
