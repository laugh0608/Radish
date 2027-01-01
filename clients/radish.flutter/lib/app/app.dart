import 'dart:async';

import 'package:flutter/material.dart';

import '../core/auth/session_controller.dart';
import '../core/auth/native_auth_controller.dart';
import '../core/config/app_environment.dart';
import '../core/platform/app_lifecycle_gateway.dart';
import '../core/theme/radish_theme.dart';
import '../core/theme/radish_theme_controller.dart';
import '../core/theme/radish_theme_preference_store.dart';
import '../core/theme/radish_motion.dart';
import '../features/connection/server_selector.dart';
import '../features/discover/data/discover_repository.dart';
import '../features/docs/data/docs_follow_up_store.dart';
import '../features/docs/data/docs_repository.dart';
import '../features/experience/data/experience_repository.dart';
import '../features/forum/data/forum_follow_up_store.dart';
import '../features/forum/data/forum_models.dart';
import '../features/forum/data/forum_repository.dart';
import '../features/leaderboard/data/leaderboard_repository.dart';
import '../features/notifications/data/notification_repository.dart';
import '../features/profile/data/profile_repository.dart';
import '../features/shell/presentation/radish_flutter_shell.dart';
import '../features/shop/data/shop_repository.dart';
import '../features/wallet/data/wallet_repository.dart';
import 'instance_follow_ups.dart';

class RadishApp extends StatefulWidget {
  const RadishApp({
    required this.environment,
    required this.sessionController,
    required this.authController,
    required this.discoverRepository,
    required this.docsRepository,
    required this.forumRepository,
    required this.profileRepository,
    required this.followUpStore,
    this.leaderboardRepository = const EmptyLeaderboardRepository(),
    this.shopRepository = const EmptyShopRepository(),
    this.walletRepository = const EmptyWalletRepository(),
    this.experienceRepository = const EmptyExperienceRepository(),
    this.docsFollowUpStore = const EmptyDocsFollowUpStore(),
    this.notificationRepository = const EmptyNotificationRepository(),
    this.appLifecycleGateway = const EmptyAppLifecycleGateway(),
    this.themeController,
    this.serverSelector,
    this.instanceFollowUps,
    this.initialForumHandoffTarget,
    super.key,
  });

  final AppEnvironment environment;
  final SessionController sessionController;
  final NativeAuthController authController;
  final DiscoverRepository discoverRepository;
  final DocsRepository docsRepository;
  final ForumRepository forumRepository;
  final ProfileRepository profileRepository;
  final ForumFollowUpStore followUpStore;
  final LeaderboardRepository leaderboardRepository;
  final ShopRepository shopRepository;
  final WalletRepository walletRepository;
  final ExperienceRepository experienceRepository;
  final DocsFollowUpStore docsFollowUpStore;
  final NotificationRepository notificationRepository;
  final AppLifecycleGateway appLifecycleGateway;
  final RadishThemeController? themeController;
  final ServerSelector? serverSelector;
  final InstanceFollowUps? instanceFollowUps;
  final ForumDetailHandoffTarget? initialForumHandoffTarget;

  @override
  State<RadishApp> createState() => _RadishAppState();
}

class _RadishAppState extends State<RadishApp> {
  late RadishThemeController _themeController;
  late bool _ownsThemeController;

  @override
  void initState() {
    super.initState();
    _attachThemeController();
    widget.sessionController.addListener(_syncSession);
    unawaited(_themeController.restore());
    if (!widget.sessionController.state.isRestoring) _syncSession();
    unawaited(widget.sessionController.restore());
  }

  @override
  void didUpdateWidget(covariant RadishApp oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.sessionController != widget.sessionController) {
      oldWidget.sessionController.removeListener(_syncSession);
      widget.sessionController.addListener(_syncSession);
      unawaited(widget.sessionController.restore());
      _syncSession();
    }

    if (oldWidget.instanceFollowUps != widget.instanceFollowUps) {
      oldWidget.instanceFollowUps?.bind(null);
      _syncSession();
    }
    if (oldWidget.themeController != widget.themeController) {
      if (_ownsThemeController) {
        _themeController.dispose();
      }
      _attachThemeController();
      unawaited(_themeController.restore());
      _syncSession();
    }
  }

  @override
  void dispose() {
    widget.sessionController.removeListener(_syncSession);
    widget.instanceFollowUps?.bind(null);
    if (_ownsThemeController) {
      _themeController.dispose();
    }
    super.dispose();
  }

  void _attachThemeController() {
    _ownsThemeController = widget.themeController == null;
    _themeController = widget.themeController ??
        RadishThemeController(
          preferenceStore: InMemoryRadishThemePreferenceStore(),
          entitlementGateway: const EmptyRadishThemeEntitlementGateway(),
        );
  }

  void _syncSession() {
    if (widget.sessionController.state.isAnonymous) {
      unawaited(widget.serverSelector?.controller.restore());
    }
    final session = widget.sessionController.state.session;
    if (widget.instanceFollowUps?.bind(session) == true) {
      widget.serverSelector?.resetNavigation();
    }
    unawaited(
      _themeController.syncSession(
        instance: session?.instance,
        userId: session?.userId,
        accessToken: session?.accessToken,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        widget.sessionController,
        _themeController,
      ]),
      builder: (context, child) {
        final sessionState = widget.sessionController.state;
        final themeState = _themeController.state;
        final theme = buildRadishTheme(themeState.effectiveTheme);
        final disableAnimations = View.of(context)
            .platformDispatcher
            .accessibilityFeatures
            .disableAnimations;

        return MaterialApp(
          navigatorKey: widget.serverSelector?.navigatorKey,
          title: 'Radish Flutter',
          debugShowCheckedModeBanner: false,
          theme: theme,
          darkTheme: theme,
          themeMode: themeState.effectiveTheme.brightness == Brightness.dark
              ? ThemeMode.dark
              : ThemeMode.light,
          themeAnimationDuration:
              disableAnimations ? Duration.zero : RadishMotion.standard,
          home: sessionState.isRestoring || themeState.isRestoring
              ? _RadishLaunchGate(controller: widget.sessionController)
              : RadishFlutterShell(
                  environment: widget.environment,
                  onOpenServers: widget.serverSelector?.openSettings,
                  sessionController: widget.sessionController,
                  authController: widget.authController,
                  discoverRepository: widget.discoverRepository,
                  docsRepository: widget.docsRepository,
                  forumRepository: widget.forumRepository,
                  profileRepository: widget.profileRepository,
                  leaderboardRepository: widget.leaderboardRepository,
                  shopRepository: widget.shopRepository,
                  walletRepository: widget.walletRepository,
                  experienceRepository: widget.experienceRepository,
                  followUpStore:
                      widget.instanceFollowUps?.forum ?? widget.followUpStore,
                  docsFollowUpStore: widget.instanceFollowUps?.docs ??
                      widget.docsFollowUpStore,
                  notificationRepository: widget.notificationRepository,
                  appLifecycleGateway: widget.appLifecycleGateway,
                  themeController: _themeController,
                  initialForumHandoffTarget: widget.initialForumHandoffTarget,
                ),
        );
      },
    );
  }
}

class _RadishLaunchGate extends StatelessWidget {
  const _RadishLaunchGate({required this.controller});

  final SessionController controller;

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    if (state.isRestoring && state.waitingForKeychain) {
      return _buildKeychainPrompt(context);
    }
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 24),
                Text(
                  '正在恢复会话',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                Text(
                  '进入应用前，正在检查本地是否已有可复用的登录会话。',
                  style: Theme.of(context).textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildKeychainPrompt(BuildContext context) {
    final macos = Theme.of(context).platform == TargetPlatform.macOS;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    macos ? '正在等待钥匙串' : '正在等待安全存储',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '${macos ? '请检查 macOS 的钥匙串提示。' : '请检查设备的安全存储提示。'}'
                    '以游客身份进入会跳过本次恢复，保留原有登录记录。读取结束前暂时无法登录或切换服务器。',
                    style: Theme.of(context).textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: controller.skipKeychainRestore,
                        child: const Text('以游客身份进入'),
                      ),
                      FilledButton(
                        onPressed: controller.keepWaitingForKeychain,
                        child: const Text('继续等待'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
