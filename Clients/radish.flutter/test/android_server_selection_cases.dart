part of 'native_instance_discovery_test.dart';

void registerAndroidServerSelectionCases(Map<String, dynamic> document) {
  group('Android server selection', () {
    const savedKey = ServerSelectionController.storageKey;
    const activeKey = ActiveServerStore.storageKey;
    final address = find.byKey(const Key('server-address'));
    final account = find.byKey(const Key('radish-account-action'));
    late _ServerTraffic traffic;
    late InMemoryStringPreferenceStore preferences;
    late InMemorySecureValueStore secure;
    late List<String> lifecycle;
    late bool failRead;

    setUp(() {
      traffic = _ServerTraffic(document);
      preferences = InMemoryStringPreferenceStore();
      secure = InMemorySecureValueStore();
      lifecycle = [];
      failRead = false;
    });

    void prepare(WidgetTester tester, Size size) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      traffic.mockBrowser(tester);
      final messenger = tester.binding.defaultBinaryMessenger;
      for (final name in [
        'session_store',
        'forum_follow_up',
        'docs_follow_up',
        'app_lifecycle'
      ]) {
        final channel = MethodChannel('radish.flutter/$name');
        messenger.setMockMethodCallHandler(channel, (call) async {
          if (name == 'app_lifecycle') lifecycle.add(call.method);
          if (name == 'session_store' && call.method == 'read' && failRead) {
            throw PlatformException(code: 'read_failed');
          }
          return null;
        });
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      }
    }

    Future<void> launch(WidgetTester tester, {RadishThemeId? theme}) async {
      await tester.pumpWidget(NativeServerHost(
        key: UniqueKey(),
        platform: RadishPlatformKind.android,
        buildEnvironment: _development.environment,
        preferences: preferences,
        secureValues: secure,
        themePreferences:
            InMemoryRadishThemePreferenceStore(initialTheme: theme),
      ));
      await tester.pumpAndSettle();
    }

    RadishApp app(WidgetTester tester) => tester.widget(find.byType(RadishApp));

    Future<void> tap(WidgetTester tester, Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> open(WidgetTester tester) async {
      await tap(tester, account);
      await tap(tester, find.text('服务器选择'));
      expect(find.textContaining('目前仅支持验证并保存地址'), findsOneWidget);
      expect(find.text('切换到已保存的服务器'), findsNothing);
      expect(find.text('切回构建服务器'), findsNothing);
    }

    Future<void> close(WidgetTester tester) async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(address, findsNothing);
      expect(lifecycle, isEmpty);
    }

    test(
        'the local Android development TLS exception never applies to discovery',
        () async {
      final environment =
          AppEnvironment.fromDartDefines(isAndroid: true, defines: const {});
      expect(environment.allowLocalDevelopmentCertificates, isTrue);
      final selection = ServerSelectionController(
        discovery: NativeInstanceDiscovery(environment),
        preferences: preferences,
        verifySavedOnRestore: false,
      );
      addTearDown(selection.dispose);
      await selection.restore();
      // _Client 未实现 badCertificateCallback，设置证书例外会直接导致测试失败。
      final client = _Client(_Response.json(document),
          error: const HandshakeException('untrusted'));
      await HttpOverrides.runZoned(() => selection.verify(_local),
          createHttpClient: (_) => client);
      expect(client.requests.single.path, '/connect/radish-instance');
      expect(selection.failure, InstanceDiscoveryFailure.untrustedCertificate);
      expect(selection.candidate, isNull);
      expect(await preferences.read(savedKey), isNull);
    });

    testWidgets(
        'phone saves anonymously, restarts locally and still logs in at the build site',
        (tester) => traffic.run(() async {
              prepare(tester, const Size(390, 844));
              final unrelatedActive = jsonEncode(_serverB.toJson());
              await preferences.write(activeKey, unrelatedActive);
              await secure.write(
                  SecureSessionStore.boundStorageKey, 'other session');
              await secure.write(
                  SecureAuthorizationAttemptStore.boundStorageKey,
                  'other attempt');
              await launch(tester);
              expect(app(tester).sessionController.verifyInstance, isNull);
              expect(app(tester).instanceFollowUps, isNull);
              expect(app(tester).serverSelector!.controller.onActivate, isNull);
              await open(tester);
              expect(find.byType(BottomSheet), findsOneWidget);
              tester.view.viewInsets = const FakeViewPadding(bottom: 285);
              addTearDown(tester.view.resetViewInsets);
              await tester.enterText(address, _serverB.origin);
              await tester.testTextInput.receiveAction(TextInputAction.done);
              await tester.pumpAndSettle();
              expect(await preferences.read(savedKey), isNull);
              await tap(tester, find.text('确认保存'));
              expect(jsonDecode((await preferences.read(savedKey))!),
                  _serverB.toJson());
              expect(find.text('切换到已保存的服务器'), findsNothing);
              expect(traffic.browser, isEmpty);
              final candidate = traffic.requests
                  .where((r) => r.$1.origin == _serverB.origin)
                  .single;
              expect(candidate.$1.path, '/connect/radish-instance');
              expect(candidate.$2.followRedirects, isFalse);
              expect(candidate.$2.headers.values.keys,
                  unorderedEquals(['accept', 'accept-encoding']));
              tester.view.resetViewInsets();
              await tester.pumpAndSettle();
              await close(tester);
              await tap(tester, find.text('论坛'));
              expect(find.text('站点 A 的置顶帖'), findsOneWidget);
              traffic.requests.clear();
              await launch(tester);
              final selection = app(tester).serverSelector!.controller;
              expect(selection.saved, _serverB);
              expect(selection.status, ServerSelectionStatus.idle);
              expect(selection.active, isNull);
              await open(tester);
              expect(find.text('本机已保存'), findsOneWidget);
              await close(tester);
              await tap(tester, account);
              await tap(tester, find.text('登录').last);
              expect(traffic.browser.single.origin, _serverA.origin);
              expect(traffic.browser.single.path, '/connect/authorize');
              expect(
                  traffic.requests.every((r) => r.$1.origin == _serverA.origin),
                  isTrue);
              expect(
                  await secure.read(SecureAuthorizationAttemptStore.storageKey),
                  isNotNull);
              expect(await secure.read(SecureSessionStore.boundStorageKey),
                  'other session');
              expect(
                  await secure
                      .read(SecureAuthorizationAttemptStore.boundStorageKey),
                  'other attempt');
              expect(await preferences.read(activeKey), unrelatedActive);
            }));

    testWidgets(
        'tablet keeps the old identity through a failure and back until replacement is confirmed',
        (tester) => traffic.run(() async {
              prepare(tester, const Size(800, 960));
              final previous = jsonEncode(_serverA.toJson());
              await preferences.write(savedKey, previous);
              await launch(tester, theme: RadishThemeId.guofeng);
              await open(tester);
              expect(find.byType(Dialog), findsOneWidget);
              await tester.enterText(address, 'http://community.radishx.com');
              await tap(tester, find.text('验证地址'));
              expect(find.textContaining('请输入完整的 HTTPS'), findsOneWidget);
              expect(await preferences.read(savedKey), previous);
              await tester.enterText(address, _serverB.origin);
              await tester.pumpAndSettle();
              await tap(tester, find.text('验证地址'));
              expect(find.text('确认替换'), findsOneWidget);
              await close(tester);
              expect(await preferences.read(savedKey), previous);
              await open(tester);
              await tester.enterText(address, _serverB.origin);
              await tap(tester, find.text('验证地址'));
              await tap(tester, find.text('确认替换'));
              expect(jsonDecode((await preferences.read(savedKey))!),
                  _serverB.toJson());
              expect(await preferences.read(activeKey), isNull);
              expect(app(tester).environment.gatewayBaseUrl, _serverA.origin);
              expect(traffic.browser, isEmpty);
              await close(tester);
            }));

    testWidgets(
        'restored v1 sessions see the current address without candidate actions',
        (tester) => traffic.run(() async {
              prepare(tester, const Size(390, 844));
              await preferences.write(savedKey, jsonEncode(_serverB.toJson()));
              await SecureSessionStore(secureValues: secure).write(AuthSession(
                accessToken: 'token-a',
                refreshToken: 'refresh-a',
                userId: '42',
                expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
              ));
              await launch(tester);
              expect(
                  app(tester).sessionController.state.isAuthenticated, isTrue);
              await tap(tester, account);
              expect(find.text(_serverA.origin), findsOneWidget);
              expect(find.text('服务器选择'), findsNothing);
              expect(
                  traffic.requests.every((r) => r.$1.origin == _serverA.origin),
                  isTrue);
              expect(
                  traffic.requests.any((r) =>
                      r.$2.headers.values['authorization']?.single ==
                      'Bearer token-a'),
                  isTrue);
              expect(await secure.read(SecureSessionStore.boundStorageKey),
                  isNull);
            }));

    testWidgets(
        'failed legacy initialization blocks startup and can retry without activating a candidate',
        (tester) => traffic.run(() async {
              prepare(tester, const Size(390, 844));
              failRead = true;
              await preferences.write(savedKey, jsonEncode(_serverB.toJson()));
              await launch(tester);
              expect(find.byType(RadishApp), findsNothing);
              expect(find.text('重新选择服务器'), findsNothing);
              expect(traffic.requests, isEmpty);
              failRead = false;
              await tap(tester, find.text('重试读取'));
              expect(app(tester).serverSelector!.controller.saved, _serverB);
              expect(
                  traffic.requests.every((r) => r.$1.origin == _serverA.origin),
                  isTrue);
            }));
  });
}
