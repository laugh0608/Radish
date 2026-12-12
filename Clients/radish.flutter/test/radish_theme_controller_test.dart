import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:radish_flutter/core/theme/radish_theme.dart';
import 'package:radish_flutter/core/theme/radish_theme_controller.dart';
import 'package:radish_flutter/core/theme/radish_theme_preference_store.dart';

void main() {
  const first = (
    origin: 'https://community.radishx.com',
    instanceId: 'bf61488b-c1d6-4397-a7ec-c62990b69b17',
    issuer: 'https://community.radishx.com/',
  );
  const replaced = (
    origin: 'https://community.radishx.com',
    instanceId: '2916ac45-4d16-4106-a2a0-993676725b4f',
    issuer: 'https://community.radishx.com/',
  );
  const active = RadishThemeEntitlement(
    benefitId: 53,
    themeId: RadishThemeId.sakura,
    isActive: true,
    canActivate: false,
    canDeactivate: true,
  );

  test(
      'same user on another instance loses preview and entitlements before reload',
      () async {
    final gateway = _ThemeGateway(entitlements: const [active]);
    final controller = RadishThemeController(
      preferenceStore: InMemoryRadishThemePreferenceStore(
          initialTheme: RadishThemeId.defaultTheme),
      entitlementGateway: gateway,
    );
    await controller.restore();
    await controller.syncSession(
        userId: '42', accessToken: 'a', instance: first);
    expect(controller.state.currentTheme, RadishThemeId.sakura);
    controller.previewTheme(RadishThemeId.darkNight);
    gateway.error = StateError('unavailable');
    final reload = controller.syncSession(
        userId: '42', accessToken: 'b', instance: replaced);
    expect(controller.state.entitlements, isEmpty);
    expect(controller.state.previewTheme, isNull);
    expect(controller.state.currentTheme, RadishThemeId.defaultTheme);
    await reload;
    expect(controller.state.errorMessage, isNotNull);
    expect(controller.state.entitlements, isEmpty);
    expect(controller.instance, replaced);
  });

  test(
      'late built-in preference write cannot deactivate another instance entitlement',
      () async {
    final preferences = _BlockedPreferences();
    final gateway = _ThemeGateway(entitlements: const [active]);
    final controller = RadishThemeController(
        preferenceStore: preferences, entitlementGateway: gateway);
    await controller.restore();
    await controller.syncSession(
        userId: '42', accessToken: 'a', instance: first);
    final pending = controller.selectTheme(
        themeId: RadishThemeId.defaultTheme, accessToken: 'a');
    await controller.syncSession(
        userId: '42', accessToken: 'b', instance: replaced);
    preferences.release.complete();
    await pending;
    expect(gateway.deactivatedBenefitIds, isEmpty);
    expect(controller.state.currentTheme, RadishThemeId.sakura);
    await controller.syncSession(userId: null, accessToken: null);
    expect(controller.state.currentTheme, RadishThemeId.defaultTheme);
  });

  test('restores only a built-in preference', () async {
    final controller = RadishThemeController(
      preferenceStore: InMemoryRadishThemePreferenceStore(
        initialTheme: RadishThemeId.defaultTheme,
      ),
      entitlementGateway: _ThemeGateway(),
    );

    await controller.restore();

    expect(controller.state.currentTheme, RadishThemeId.defaultTheme);
    expect(controller.state.preferredBuiltInTheme, RadishThemeId.defaultTheme);
    expect(controller.state.isRestoring, isFalse);
  });

  test(
      'uses active server entitlement and retains it on same-user refresh error',
      () async {
    final gateway = _ThemeGateway(
      entitlements: const [
        RadishThemeEntitlement(
          benefitId: 42,
          themeId: RadishThemeId.darkNight,
          isActive: true,
          canActivate: false,
          canDeactivate: true,
        ),
      ],
    );
    final controller = RadishThemeController(
      preferenceStore: InMemoryRadishThemePreferenceStore(),
      entitlementGateway: gateway,
    );
    await controller.restore();
    await controller.syncSession(
      userId: 'user-1',
      accessToken: 'token-1',
    );

    expect(controller.state.currentTheme, RadishThemeId.darkNight);

    gateway.error = StateError('offline');
    await controller.syncSession(
      userId: 'user-1',
      accessToken: 'token-1',
      force: true,
    );

    expect(controller.state.currentTheme, RadishThemeId.darkNight);
    expect(controller.state.isStale, isTrue);
    expect(controller.state.entitlements, hasLength(1));
  });

  test('account switch clears previous entitlement before new sync completes',
      () async {
    final gateway = _ThemeGateway(
      entitlements: const [
        RadishThemeEntitlement(
          benefitId: 42,
          themeId: RadishThemeId.sakura,
          isActive: true,
          canActivate: false,
          canDeactivate: true,
        ),
      ],
    );
    final controller = RadishThemeController(
      preferenceStore: InMemoryRadishThemePreferenceStore(),
      entitlementGateway: gateway,
    );
    await controller.restore();
    await controller.syncSession(
      userId: 'user-1',
      accessToken: 'token-1',
    );
    expect(controller.state.currentTheme, RadishThemeId.sakura);

    gateway.error = StateError('offline');
    await controller.syncSession(
      userId: 'user-2',
      accessToken: 'token-2',
    );

    expect(controller.state.currentTheme, RadishThemeId.guofeng);
    expect(controller.state.entitlements, isEmpty);
    expect(controller.state.isStale, isFalse);
    expect(controller.state.userId, 'user-2');
  });

  test('paid theme changes only after activation succeeds', () async {
    final gateway = _ThemeGateway(
      entitlements: const [
        RadishThemeEntitlement(
          benefitId: 84,
          themeId: RadishThemeId.sakura,
          isActive: false,
          canActivate: true,
          canDeactivate: false,
        ),
      ],
    );
    final controller = RadishThemeController(
      preferenceStore: InMemoryRadishThemePreferenceStore(),
      entitlementGateway: gateway,
    );
    await controller.restore();
    await controller.syncSession(
      userId: 'user-1',
      accessToken: 'token-1',
    );

    gateway.error = StateError('activate failed');
    await controller.selectTheme(
      themeId: RadishThemeId.sakura,
      accessToken: 'token-1',
    );
    expect(controller.state.currentTheme, RadishThemeId.guofeng);

    gateway.error = null;
    await controller.selectTheme(
      themeId: RadishThemeId.sakura,
      accessToken: 'token-1',
    );
    expect(controller.state.currentTheme, RadishThemeId.sakura);
    expect(gateway.activatedBenefitIds, [84, 84]);
  });

  test('selecting built-in theme deactivates active entitlement', () async {
    final store = InMemoryRadishThemePreferenceStore();
    final gateway = _ThemeGateway(
      entitlements: const [
        RadishThemeEntitlement(
          benefitId: 42,
          themeId: RadishThemeId.darkNight,
          isActive: true,
          canActivate: false,
          canDeactivate: true,
        ),
      ],
    );
    final controller = RadishThemeController(
      preferenceStore: store,
      entitlementGateway: gateway,
    );
    await controller.restore();
    await controller.syncSession(
      userId: 'user-1',
      accessToken: 'token-1',
    );

    await controller.selectTheme(
      themeId: RadishThemeId.defaultTheme,
      accessToken: 'token-1',
    );

    expect(gateway.deactivatedBenefitIds, [42]);
    expect(controller.state.currentTheme, RadishThemeId.defaultTheme);
    expect(await store.readBuiltInTheme(), RadishThemeId.defaultTheme);
  });

  test('logout returns to built-in theme and clears entitlements', () async {
    final gateway = _ThemeGateway(
      entitlements: const [
        RadishThemeEntitlement(
          benefitId: 42,
          themeId: RadishThemeId.darkNight,
          isActive: true,
          canActivate: false,
          canDeactivate: true,
        ),
      ],
    );
    final controller = RadishThemeController(
      preferenceStore: InMemoryRadishThemePreferenceStore(),
      entitlementGateway: gateway,
    );
    await controller.restore();
    await controller.syncSession(
      userId: 'user-1',
      accessToken: 'token-1',
    );

    await controller.syncSession(userId: null, accessToken: null);

    expect(controller.state.currentTheme, RadishThemeId.guofeng);
    expect(controller.state.entitlements, isEmpty);
    expect(controller.state.userId, isNull);
  });

  test('late activation response cannot restore a logged-out entitlement',
      () async {
    final activationBlock = Completer<void>();
    final gateway = _ThemeGateway(
      entitlements: const [
        RadishThemeEntitlement(
          benefitId: 84,
          themeId: RadishThemeId.sakura,
          isActive: false,
          canActivate: true,
          canDeactivate: false,
        ),
      ],
    )..activationBlock = activationBlock;
    final controller = RadishThemeController(
      preferenceStore: InMemoryRadishThemePreferenceStore(),
      entitlementGateway: gateway,
    );
    await controller.restore();
    await controller.syncSession(
      userId: 'user-1',
      accessToken: 'token-1',
    );

    final activation = controller.selectTheme(
      themeId: RadishThemeId.sakura,
      accessToken: 'token-1',
    );
    await Future<void>.delayed(Duration.zero);
    await controller.syncSession(userId: null, accessToken: null);
    activationBlock.complete();
    await activation;

    expect(controller.state.currentTheme, RadishThemeId.guofeng);
    expect(controller.state.entitlements, isEmpty);
    expect(controller.state.userId, isNull);
  });
}

class _BlockedPreferences extends InMemoryRadishThemePreferenceStore {
  final release = Completer<void>();

  @override
  Future<void> writeBuiltInTheme(RadishThemeId themeId) async {
    await release.future;
    await super.writeBuiltInTheme(themeId);
  }
}

class _ThemeGateway implements RadishThemeEntitlementGateway {
  _ThemeGateway({this.entitlements = const []});

  List<RadishThemeEntitlement> entitlements;
  Object? error;
  Completer<void>? activationBlock;
  final List<int> activatedBenefitIds = [];
  final List<int> deactivatedBenefitIds = [];

  @override
  Future<List<RadishThemeEntitlement>> getThemeEntitlements({
    required String accessToken,
  }) async {
    _throwIfNeeded();
    return entitlements;
  }

  @override
  Future<RadishThemeEntitlementActionResult> activateTheme({
    required String accessToken,
    required int benefitId,
  }) async {
    activatedBenefitIds.add(benefitId);
    await activationBlock?.future;
    _throwIfNeeded();
    return RadishThemeEntitlementActionResult(
      benefitId: benefitId,
      isActive: true,
    );
  }

  @override
  Future<RadishThemeEntitlementActionResult> deactivateTheme({
    required String accessToken,
    required int benefitId,
  }) async {
    deactivatedBenefitIds.add(benefitId);
    _throwIfNeeded();
    return RadishThemeEntitlementActionResult(
      benefitId: benefitId,
      isActive: false,
    );
  }

  void _throwIfNeeded() {
    final error = this.error;
    if (error != null) {
      throw error;
    }
  }
}
