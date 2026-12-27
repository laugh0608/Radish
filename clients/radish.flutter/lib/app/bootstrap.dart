import 'dart:async';

import 'package:flutter/material.dart';

import '../core/auth/session_controller.dart';
import '../core/auth/native_auth_controller.dart';
import '../core/auth/native_auth_gateway.dart';
import '../core/auth/session_store.dart';
import '../core/auth/authorization_code_exchange_service.dart';
import '../core/auth/session_refresh_service.dart';
import '../core/config/app_environment.dart';
import '../core/network/radish_api_client.dart';
import '../core/network/radish_api_endpoints.dart';
import '../core/network/native_instance_discovery.dart';
import '../core/storage/secure_value_store.dart';
import '../core/storage/string_preference_store.dart';
import '../core/theme/radish_theme.dart';
import '../core/theme/radish_theme_controller.dart';
import '../core/theme/radish_theme_preference_store.dart';
import '../features/connection/active_server_store.dart';
import '../features/connection/server_selection_controller.dart';
import '../features/connection/server_selector.dart';
import '../features/discover/data/discover_repository.dart';
import '../features/docs/data/docs_repository.dart';
import '../features/experience/data/experience_repository.dart';
import '../features/forum/data/forum_repository.dart';
import '../features/leaderboard/data/leaderboard_repository.dart';
import '../features/notifications/data/notification_repository.dart';
import '../features/profile/data/profile_repository.dart';
import '../features/shop/data/shop_repository.dart';
import '../features/shop/data/shop_theme_entitlement_gateway.dart';
import '../features/wallet/data/wallet_repository.dart';
import '../shared/icons/radish_icons.dart';
import 'app.dart';
import 'platform_services.dart';

part 'native_server_host.dart';

class RadishBootstrap {
  const RadishBootstrap();

  Future<void> run() async {
    WidgetsFlutterBinding.ensureInitialized();

    final environment = AppEnvironment.developmentForCurrentPlatform();
    final platform = RadishPlatformKind.current();
    if (platform.serverSelection != ServerSelectionMode.disabled) {
      runApp(NativeServerHost(
        platform: platform,
        buildEnvironment: environment,
        preferences: SharedPreferencesStringPreferenceStore(),
        secureValues: FlutterSecureValueStore(),
        themePreferences: SharedPreferencesRadishThemePreferenceStore(),
      ));
      return;
    }
    final platformServices = RadishPlatformServices.forPlatform(platform);
    runApp(_createApp(environment, platformServices,
        themePreferences: SharedPreferencesRadishThemePreferenceStore()));
  }

  static RadishApp _createApp(
    AppEnvironment environment,
    RadishPlatformServices platformServices, {
    required RadishThemePreferenceStore themePreferences,
    ServerSelector? serverSelector,
    InstanceRequestScope? requestScope,
  }) {
    // 实例认证和请求隔离不要求平台开放切站。
    final boundSelector =
        platformServices.platform.bindsInstance ? serverSelector! : null;
    assert((requestScope != null) == (boundSelector != null));
    final discovery = boundSelector?.controller.discovery;
    final sessionController = SessionController(
      sessionStore: platformServices.sessionStore,
      verifyInstance: discovery?.verifyCurrent,
      refreshService: SessionRefreshService(environment: environment),
    );
    final authController = NativeAuthController(
      environment: environment,
      sessionController: sessionController,
      gateway: platformServices.authGateway,
      confirmLogin: boundSelector?.confirmLogin,
      exchangeService: HttpAuthorizationCodeExchangeService(
        environment: environment,
        instanceBound: discovery != null,
      ),
    );
    final apiClient = HttpRadishApiClient(
      environment: environment,
      requestScope: requestScope,
      sessionEpoch:
          discovery == null ? null : () => sessionController.sessionEpoch,
      bearerTokenResolver: ({
        rejectedAccessToken,
        required forceRefresh,
      }) {
        return sessionController.resolveAccessToken(
          rejectedAccessToken: rejectedAccessToken,
          forceRefresh: forceRefresh,
        );
      },
    );
    final apiEndpoints = RadishApiEndpoints(environment);
    final discoverRepository = HttpDiscoverRepository(
      apiClient: apiClient,
      endpoints: apiEndpoints,
    );
    final docsRepository = HttpDocsRepository(
      apiClient: apiClient,
      endpoints: apiEndpoints,
    );
    final forumRepository = HttpForumRepository(
      apiClient: apiClient,
      endpoints: apiEndpoints,
    );
    final profileRepository = HttpProfileRepository(
      apiClient: apiClient,
      endpoints: apiEndpoints,
    );
    final leaderboardRepository = HttpLeaderboardRepository(
      apiClient: apiClient,
      endpoints: apiEndpoints,
    );
    final notificationRepository = HttpNotificationRepository(
      apiClient: discovery != null
          ? apiClient
          : HttpRadishApiClient.singleInstanceSession(
              environment: environment,
              sessionEpoch: () => sessionController.sessionEpoch,
              userId: () => sessionController.state.session?.userId,
              bearerTokenResolver: sessionController.resolveAccessToken,
            ),
      endpoints: apiEndpoints,
    );
    final shopRepository = HttpShopRepository(
      apiClient: apiClient,
      endpoints: apiEndpoints,
    );
    final themeController = RadishThemeController(
      preferenceStore: themePreferences,
      entitlementGateway: ShopThemeEntitlementGateway(
        shopRepository: shopRepository,
        benefitActionRepository: shopRepository,
      ),
    );
    final walletRepository = HttpWalletRepository(
      apiClient: apiClient,
      endpoints: apiEndpoints,
    );
    final experienceRepository = HttpExperienceRepository(
      apiClient: apiClient,
      endpoints: apiEndpoints,
    );

    return RadishApp(
      key: serverSelector == null ? null : ObjectKey(serverSelector),
      environment: environment,
      serverSelector: serverSelector,
      sessionController: sessionController,
      authController: authController,
      discoverRepository: discoverRepository,
      docsRepository: docsRepository,
      forumRepository: forumRepository,
      profileRepository: profileRepository,
      leaderboardRepository: leaderboardRepository,
      shopRepository: shopRepository,
      walletRepository: walletRepository,
      experienceRepository: experienceRepository,
      followUpStore: platformServices.followUpStore,
      instanceFollowUps: platformServices.instanceFollowUps,
      docsFollowUpStore: platformServices.docsFollowUpStore,
      notificationRepository: notificationRepository,
      appLifecycleGateway: platformServices.appLifecycleGateway,
      themeController: themeController,
    );
  }
}
