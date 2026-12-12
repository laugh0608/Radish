part of 'smoke_test.dart';

void registerSmokeServerSelectionCases() {
  group('macOS guest server selection', () {
    const environment = AppEnvironment.development();
    late InMemoryNativeAuthGateway gateway;
    late InMemoryForumFollowUpStore followUp;
    late SessionController session;
    late ServerSelector selector;
    late NativeAuthController auth;

    Future<void> launch(WidgetTester tester,
        {bool signedIn = false, bool mac = true}) async {
      gateway = InMemoryNativeAuthGateway();
      followUp = InMemoryForumFollowUpStore();
      session = SessionController(
        sessionStore: InMemorySessionStore(
          initialSession: signedIn
              ? AuthSession(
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
        exchangeService: const _FakeAuthorizationCodeExchangeService(),
      );
      await tester.pumpWidget(RadishApp(
        environment: environment,
        sessionController: session,
        authController: auth,
        serverSelector: mac ? selector : null,
        discoverRepository: _FakeDiscoverRepository(),
        docsRepository: _FakeDocsRepository(),
        forumRepository: _FakeForumRepository(),
        profileRepository: _FakeProfileRepository(),
        followUpStore: followUp,
      ));
      await tester.pumpAndSettle();
    }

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
      expect(await gateway.takeAuthorizationAttempt(), isNotNull);
      expect(await followUp.readPendingPostLoginTarget(), isNotNull);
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
