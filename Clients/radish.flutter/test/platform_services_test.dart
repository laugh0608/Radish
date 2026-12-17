import 'package:flutter_test/flutter_test.dart';
import 'package:radish_flutter/app/platform_services.dart';
import 'package:radish_flutter/core/auth/native_auth_gateway.dart';
import 'package:radish_flutter/core/auth/session_store.dart';
import 'package:radish_flutter/core/platform/app_lifecycle_gateway.dart';
import 'package:radish_flutter/core/storage/secure_value_store.dart';
import 'package:radish_flutter/core/storage/string_preference_store.dart';
import 'package:radish_flutter/features/docs/data/docs_follow_up_store.dart';
import 'package:radish_flutter/features/forum/data/forum_follow_up_store.dart';

void main() {
  test(
      'Android and macOS switch sites but only macOS probes inactive candidates on launch',
      () {
    expect(RadishPlatformKind.android.serverSelection,
        ServerSelectionMode.switching);
    expect(RadishPlatformKind.android.verifyCandidateOnRestore, isFalse);
    expect(RadishPlatformKind.macos.verifyCandidateOnRestore, isTrue);
    expect(RadishPlatformKind.macos.serverSelection,
        ServerSelectionMode.switching);
    expect(
        RadishPlatformKind.ios.serverSelection, ServerSelectionMode.disabled);
    expect(RadishPlatformKind.unsupported.serverSelection,
        ServerSelectionMode.disabled);
  });

  test('Android binds the active site and keeps its lifecycle bridge', () {
    final services = RadishPlatformServices.forPlatform(
      RadishPlatformKind.android,
      secureValues: InMemorySecureValueStore(),
      preferences: InMemoryStringPreferenceStore(),
    );

    expect((services.sessionStore as SecureSessionStore).instanceBound, isTrue);
    expect(services.instanceFollowUps, isNotNull);
    expect(services.authGateway, isA<PlatformNativeAuthGateway>());
    expect(services.followUpStore, isA<InMemoryForumFollowUpStore>());
    expect(services.docsFollowUpStore, isA<InMemoryDocsFollowUpStore>());
    expect(services.appLifecycleGateway, isA<PlatformAppLifecycleGateway>());
  });

  test('iOS selects secure persistence without Android task semantics', () {
    final services = RadishPlatformServices.forPlatform(
      RadishPlatformKind.ios,
      secureValues: InMemorySecureValueStore(),
      preferences: InMemoryStringPreferenceStore(),
    );

    expect(services.sessionStore, isA<SecureSessionStore>());
    expect(services.authGateway, isA<PlatformNativeAuthGateway>());
    expect(services.followUpStore, isA<PersistentForumFollowUpStore>());
    expect(services.docsFollowUpStore, isA<PersistentDocsFollowUpStore>());
    expect(services.appLifecycleGateway, isA<EmptyAppLifecycleGateway>());
  });

  test('macOS selects secure persistence without Android task semantics', () {
    final services = RadishPlatformServices.forPlatform(
      RadishPlatformKind.macos,
      secureValues: InMemorySecureValueStore(),
      preferences: InMemoryStringPreferenceStore(),
    );

    expect(services.sessionStore, isA<SecureSessionStore>());
    expect(services.authGateway, isA<PlatformNativeAuthGateway>());
    expect(services.instanceFollowUps, isNotNull);
    expect(services.followUpStore, isA<InMemoryForumFollowUpStore>());
    expect(services.docsFollowUpStore, isA<InMemoryDocsFollowUpStore>());
    expect(services.appLifecycleGateway, isA<EmptyAppLifecycleGateway>());
  });

  test('unsupported platforms remain explicit in-memory development shells',
      () {
    final services = RadishPlatformServices.forPlatform(
      RadishPlatformKind.unsupported,
    );

    expect(services.sessionStore, isA<InMemorySessionStore>());
    expect(services.authGateway, isA<InMemoryNativeAuthGateway>());
    expect(services.followUpStore, isA<InMemoryForumFollowUpStore>());
    expect(services.docsFollowUpStore, isA<InMemoryDocsFollowUpStore>());
    expect(services.appLifecycleGateway, isA<EmptyAppLifecycleGateway>());
  });
}
