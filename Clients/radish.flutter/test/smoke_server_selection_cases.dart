part of 'smoke_test.dart';

void registerSmokeServerSelectionCases() {
  group('macOS guest server selection', () {
    const environment = AppEnvironment.development();
    const identity = (
      origin: 'https://localhost:5000',
      instanceId: '36b9ce13-1403-43ec-bf05-45585de43636',
      issuer: 'https://localhost:5000/',
    );
    var discoveryEnabled = true;
    late InMemoryNativeAuthGateway gateway;
    late InMemoryForumFollowUpStore followUp;
    late SessionController session;
    late ServerSelector selector;
    late NativeAuthController auth;
    late InstanceFollowUps history;

    AuthSession account(String userId) => AuthSession(
          instance: identity,
          accessToken: 'token-$userId',
          refreshToken: 'refresh-$userId',
          userId: userId,
          expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
        );

    Future<void> launch(WidgetTester tester,
        {bool signedIn = false,
        bool mac = true,
        bool guestHistory = false}) async {
      gateway = InMemoryNativeAuthGateway();
      discoveryEnabled = true;
      followUp = InMemoryForumFollowUpStore();
      history = InstanceFollowUps(InMemoryStringPreferenceStore());
      if (guestHistory) {
        await history.forum.writeRecentBrowseHandoff(
            const ForumDetailHandoffTarget(postId: '900000000000000001'));
      }
      session = SessionController(
        verifyInstance: mac
            ? () async {
                if (!discoveryEnabled) {
                  throw InstanceDiscoveryFailure.unsupported;
                }
                return identity;
              }
            : null,
        sessionStore: InMemorySessionStore(
          initialSession: signedIn
              ? AuthSession(
                  instance: identity,
                  accessToken: 'existing-token',
                  refreshToken: 'existing-refresh',
                  userId: 'user-42',
                  expiresAt:
                      DateTime.now().toUtc().add(const Duration(hours: 1)),
                )
              : null,
        ),
        refreshService: _FakeSessionRefreshService.missing(),
      );
      selector = ServerSelector(ServerSelectionController(
        discovery: const NativeInstanceDiscovery(environment),
        preferences: InMemoryStringPreferenceStore(initialValues: {
          ServerSelectionController.storageKey: 'damaged',
        }),
      ));
      auth = NativeAuthController(
        environment: environment,
        sessionController: session,
        gateway: gateway,
        confirmLogin: mac ? selector.confirmLogin : null,
        exchangeService: _FakeAuthorizationCodeExchangeService(
            nextSession: account('user-42')),
      );
      await tester.pumpWidget(RadishApp(
        environment: environment,
        sessionController: session,
        authController: auth,
        serverSelector: mac ? selector : null,
        instanceFollowUps: mac ? history : null,
        discoverRepository: _FakeDiscoverRepository(),
        docsRepository: _FakeDocsRepository(),
        forumRepository: _FakeForumRepository(),
        profileRepository: _FakeProfileRepository(),
        followUpStore: followUp,
      ));
      await tester.pumpAndSettle();
    }

    testWidgets(
        'switching owner closes private menus and restores only that account history',
        (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final recent = find.byKey(const Key('radish-recent-action'));
      await launch(tester, guestHistory: true);
      expect(recent, findsOneWidget);
      await session.setSession(account('user-42'));
      await tester.pumpAndSettle();
      expect(recent, findsNothing);
      await history.docs.writeRecentDocumentTarget(
          const DocsDetailHandoffTarget(slug: 'account-only'));
      await session.setSession(account('user-43'));
      await tester.pumpAndSettle();
      expect(recent, findsNothing);
      await session.setSession(account('user-42'));
      await tester.pumpAndSettle();
      expect(recent, findsOneWidget);
      await tester.tap(recent);
      await tester.pumpAndSettle();
      expect(find.text('继续阅读文档'), findsOneWidget);
      expect(find.text('继续阅读论坛'), findsNothing);
      await session.clearSession();
      await tester.pumpAndSettle();
      expect(find.text('继续阅读文档'), findsNothing);
      expect(recent, findsNothing);
      expect(await history.docs.readRecentDocumentTarget(), isNull);
      expect(await history.forum.readRecentBrowseHandoff(), isNull);
      await _openAccountMenu(tester);
      await tester.tap(find.text('服务器选择'));
      await tester.pumpAndSettle();
      expect(find.text('官方服务'), findsOneWidget);
    });

    testWidgets(
        'successful callback restores its own tab once after the guest history is discarded',
        (tester) async {
      tester.view.physicalSize = const Size(1200, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await launch(tester, guestHistory: true);
      await tester.tap(find.text('我的'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, '登录'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('在当前服务器登录'));
      await tester.pumpAndSettle();
      final attempt = (await gateway.readAuthorizationAttempt())!;
      expect(attempt.returnContext?['tabIndex'], 4);
      await tester.tap(find.text('论坛'));
      await tester.pumpAndSettle();
      gateway.setPendingCallback(NativeAuthCallbackPayload(
          type: NativeAuthCallbackType.login,
          code: 'code',
          state: attempt.state,
          issuer: identity.issuer));
      await auth.consumePendingCallback();
      await tester.pumpAndSettle();
      expect(find.text('已登录用户 user-42'), findsOneWidget);
      expect(find.byKey(const Key('radish-recent-action')), findsNothing);
      expect(session.takeLoginReturn(), isNull);
      await tester.tap(find.text('论坛'));
      await tester.pumpAndSettle();
      await auth.consumePendingCallback();
      await tester.pumpAndSettle();
      expect(find.text('已登录用户 user-42'), findsNothing);
    });

    testWidgets('signing in from the forum list does not import guest history',
        (tester) async {
      await launch(tester, guestHistory: true);
      await tester.tap(find.byTooltip('论坛'));
      await tester.pumpAndSettle();
      await _openAccountMenu(tester);
      await tester.tap(find.text('登录').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('在当前服务器登录'));
      await tester.pumpAndSettle();
      final attempt = (await gateway.readAuthorizationAttempt())!;
      expect(attempt.returnContext?['tabIndex'], 1);
      expect(attempt.returnContext?['forumTarget'], isNull);
      gateway.setPendingCallback(NativeAuthCallbackPayload(
        type: NativeAuthCallbackType.login,
        code: 'code',
        state: attempt.state,
        issuer: identity.issuer,
      ));
      await auth.consumePendingCallback();
      await tester.pumpAndSettle();
      expect(session.state.isAuthenticated, isTrue);
      expect(await history.forum.readRecentBrowseHandoff(), isNull);
    });

    testWidgets(
        'guest menu restores preferences and keeps settings separate from login',
        (tester) async {
      await launch(tester);
      expect(selector.controller.damaged, isTrue);
      await _openAccountMenu(tester);
      await tester.tap(find.text('服务器选择'));
      await tester.pumpAndSettle();
      expect(find.textContaining('本机记录不完整'), findsOneWidget);
      expect(find.text('在当前服务器登录'), findsNothing);
      await tester.tap(find.byTooltip('关闭'));
      await tester.pumpAndSettle();
      expect(gateway.lastAuthorizeUri, isNull);
      expect(await followUp.readPendingPostLoginTarget(), isNull);
    });

    testWidgets(
        'dismissal writes no return target or attempt, confirmation signs in only on the build origin',
        (tester) async {
      await launch(tester);
      await _openAccountMenu(tester);
      await tester.tap(find.text('登录').last);
      await tester.pumpAndSettle();
      expect(find.text('选择登录服务器'), findsOneWidget);
      await tester.tap(find.byTooltip('关闭'));
      await tester.pumpAndSettle();
      expect(auth.state.isIdle, isTrue);
      expect(gateway.lastAuthorizeUri, isNull);
      expect(await gateway.takeAuthorizationAttempt(), isNull);
      expect(await followUp.readPendingPostLoginTarget(), isNull);

      await _openAccountMenu(tester);
      await tester.tap(find.text('登录').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('server-address')),
          'https://elsewhere.radishx.com');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('在当前服务器登录'));
      await tester.tap(find.text('在当前服务器登录'));
      await tester.pumpAndSettle();
      expect(gateway.lastAuthorizeUri?.origin, environment.gatewayBaseUrl);
      expect(gateway.lastAuthorizeUri?.path, '/connect/authorize');
      final attempt = await gateway.takeAuthorizationAttempt();
      expect(attempt?.instance, identity);
      expect(attempt?.returnContext?['tabIndex'], 0);
      expect(await followUp.readPendingPostLoginTarget(), isNull);
    });

    testWidgets('disabled discovery stays anonymous and login can be retried',
        (tester) async {
      await launch(tester);
      discoveryEnabled = false;
      await _openAccountMenu(tester);
      await tester.tap(find.text('登录').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('在当前服务器登录'));
      await tester.pumpAndSettle();
      expect(find.textContaining('未开放实例发现'), findsOneWidget);
      expect(await followUp.readPendingPostLoginTarget(), isNull);
      expect(await gateway.readAuthorizationAttempt(), isNull);
      expect(gateway.lastAuthorizeUri, isNull);
      discoveryEnabled = true;
      await tester.tap(find.text('重试登录'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('在当前服务器登录'));
      await tester.pumpAndSettle();
      expect((await gateway.readAuthorizationAttempt())?.instance, identity);
    });

    testWidgets(
        'direct login requests are gated and a session change invalidates the confirmation',
        (tester) async {
      await launch(tester);
      final request = auth.startLogin();
      await auth.startLogin();
      await tester.pumpAndSettle();
      expect(find.text('选择登录服务器'), findsOneWidget);
      await session.setSession(AuthSession(
        instance: identity,
        userId: 'returned-user',
        accessToken: 'from-callback',
        refreshToken: 'refresh',
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.text('在当前服务器登录'));
      await tester.pumpAndSettle();
      await request;
      expect(gateway.lastAuthorizeUri, isNull);
      expect(session.state.session?.userId, 'returned-user');
    });

    testWidgets(
        'signed-in users do not read the guest preference or get a selector',
        (tester) async {
      await launch(tester, signedIn: true);
      expect(selector.controller.damaged, isFalse);
      await _openAccountMenu(tester);
      expect(find.text('退出登录'), findsOneWidget);
      expect(find.text('服务器选择'), findsNothing);
    });

    testWidgets('other platforms keep direct login', (tester) async {
      await launch(tester, mac: false);
      await _openAccountMenu(tester);
      expect(find.text('服务器选择'), findsNothing);
      await tester.tap(find.text('登录').last);
      await tester.pumpAndSettle();
      expect(gateway.lastAuthorizeUri?.origin, environment.gatewayBaseUrl);
      expect(find.text('选择登录服务器'), findsNothing);
    });
  });
}
