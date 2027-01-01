part of 'native_instance_discovery_test.dart';

class _PendingThemeWrite extends InMemoryRadishThemePreferenceStore {
  final release = Completer<void>();

  @override
  Future<void> writeBuiltInTheme(RadishThemeId themeId) async {
    await release.future;
    await super.writeBuiltInTheme(themeId);
  }
}

class _PendingAttemptDelete extends InMemorySecureValueStore {
  final release = Completer<void>();

  @override
  Future<void> delete(String key) async {
    if (key == SecureAuthorizationAttemptStore.boundStorageKey) {
      await release.future;
    }
    await super.delete(key);
  }
}

void registerAndroidServerSelectionCases(Map<String, dynamic> document) {
  group('Android server selection', () {
    const savedKey = ServerSelectionController.storageKey;
    const activeKey = ActiveServerStore.storageKey;
    final address = find.byKey(const Key('server-address'));
    final account = find.byKey(const Key('radish-account-action'));
    late _ServerTraffic traffic;
    late _FailingPreferences preferences;
    late InMemorySecureValueStore secure;
    late List<String> lifecycle;
    const sessionKey = SecureSessionStore.boundStorageKey;
    const attemptKey = SecureAuthorizationAttemptStore.boundStorageKey;
    late List<String> legacyCalls;

    setUp(() {
      traffic = _ServerTraffic(document);
      preferences = _FailingPreferences();
      secure = InMemorySecureValueStore();
      lifecycle = [];
      legacyCalls = [];
    });

    void prepare(WidgetTester tester, Size size) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      traffic.mockBrowser(tester);
      addTearDown(() => expect(legacyCalls, isEmpty));
      final messenger = tester.binding.defaultBinaryMessenger;
      for (final name in [
        'session_store',
        'forum_follow_up',
        'docs_follow_up',
        'app_lifecycle'
      ]) {
        final channel = MethodChannel('radish.flutter/$name');
        messenger.setMockMethodCallHandler(channel, (call) async {
          if (name == 'app_lifecycle') {
            lifecycle.add(call.method);
          } else {
            legacyCalls.add('$name/${call.method}');
          }
          return null;
        });
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      }
    }

    Future<void> launch(WidgetTester tester,
        {RadishThemeId? theme,
        RadishThemePreferenceStore? themePreferences}) async {
      await tester.pumpWidget(NativeServerHost(
        key: UniqueKey(),
        platform: RadishPlatformKind.android,
        buildEnvironment: _development.environment,
        preferences: preferences,
        secureValues: secure,
        themePreferences: themePreferences ??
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
      expect(find.textContaining('切换前请先验证地址'), findsOneWidget);
    }

    Future<void> close(WidgetTester tester) async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(address, findsNothing);
      expect(lifecycle, isEmpty);
    }

    Future<void> lifecycleEvent(WidgetTester tester, AppLifecycleState state) =>
        tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          SystemChannels.lifecycle.name,
          const StringCodec().encodeMessage(state.toString()),
          null,
        );

    Future<Uri> login(WidgetTester tester) async {
      await tap(tester, account);
      await tap(tester, find.text('登录').last);
      expect(find.textContaining('登录前会验证当前服务器'), findsOneWidget);
      expect(find.text('切换到已保存的服务器'), findsNothing);
      await tap(tester, find.text('在当前服务器登录'));
      return traffic.browser.last;
    }

    String accessToken() {
      final claims = base64Url.encode(utf8.encode(jsonEncode({
        'sub': '42',
        'exp': DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600,
      })));
      return 'test.$claims.signature';
    }

    String callback(String state, {String? issuer, String? error}) =>
        jsonEncode({
          'type': 'login',
          'state': state,
          'iss': issuer ?? _serverA.issuer,
          if (error == null) 'code': 'test-code' else 'error': error,
        });

    Iterable<(Uri, _Request)> exchanges() =>
        traffic.requests.where((r) => r.$1.path == '/connect/token');

    Future<void> chooseSaved(WidgetTester tester) async {
      await open(tester);
      if (find.text('切换到已保存的服务器').evaluate().isEmpty) {
        await tap(tester, find.text('验证地址'));
      }
      await tap(tester, find.text('切换到已保存的服务器'));
    }

    Future<void> signIn(WidgetTester tester, ServerIdentity site) async {
      final authorize = await login(tester);
      expect(authorize.origin, site.origin);
      traffic.accessToken =
          accessToken().replaceFirst('signature', site.instanceId);
      traffic.callback =
          callback(authorize.queryParameters['state']!, issuer: site.issuer);
      await traffic.signalCallback(tester);
      await tester.pumpAndSettle();
      expect(app(tester).sessionController.state.session?.instance, site);
      expect(exchanges().last.$1.origin, site.origin);
    }

    Future<void> notifications(WidgetTester tester) async {
      await tap(tester, find.byKey(const Key('radish-notification-action')));
      await tap(tester, find.text('查看通知'));
    }

    void expectGroupWrite(ServerIdentity site) {
      final write =
          traffic.requests.where((r) => r.$1.path == _markInboxPath).single;
      expect(write.$1.origin, site.origin);
      expect(write.$2.headers.values['authorization'],
          ['Bearer ${traffic.accessToken}']);
      expect(jsonDecode((write.$2 as _InboxWrite).body.toString()), {
        'groupIds': [_inboxGroupId],
      });
    }

    Future<void> openComment(WidgetTester tester, ServerIdentity site,
        {bool alreadyRead = false}) async {
      final name = site == _serverA ? 'A' : 'B';
      final target = site == _serverA ? _targetA : _targetB;
      await notifications(tester);
      expect(find.text('站点 ${name == 'A' ? 'B' : 'A'} 的留言'), findsNothing);
      await tap(tester, find.text('站点 $name 的留言'));
      expect(find.text('站点 $name 的评论'), findsOneWidget);
      expect(find.textContaining('标记已读失败'), findsNothing);
      final inbox = traffic.requests
          .where((r) => r.$1.path.startsWith('/api/v1/Notification/'));
      expect(inbox.map((r) => r.$1.path).toSet(), {
        _inboxPath,
        if (!alreadyRead) _markInboxPath,
      });
      for (final entry in inbox.where((r) => r.$1.path == _inboxPath)) {
        expect(entry.$1.origin, site.origin);
        expect(entry.$1.queryParameters, {'pageSize': '20'});
        expect(entry.$2.headers.values['authorization'],
            ['Bearer ${traffic.accessToken}']);
      }
      if (!alreadyRead) expectGroupWrite(site);
      final detail = traffic.business
          .where((uri) => uri.path.startsWith('/api/v1/Post/GetById/'))
          .single;
      expect(detail.origin, site.origin);
      expect(detail.path, '/api/v1/Post/GetById/${target.publicId}');
      final navigation = traffic.business
          .where((uri) => uri.path == '/api/v1/Comment/GetNavigation')
          .single;
      expect(navigation.origin, site.origin);
      expect(navigation.queryParameters['postId'], _inboxPostId);
      expect(navigation.queryParameters['commentId'], target.commentId);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('帖子详情'), findsNothing);
      expect(
          find.byKey(const Key('radish-notification-action')), findsOneWidget);
    }

    testWidgets(
        'activation waits for outstanding built-in theme writes before rebuilding',
        (tester) => traffic.run(() async {
              prepare(tester, const Size(800, 960));
              final pending = _PendingThemeWrite();
              await launch(tester, themePreferences: pending);
              final current = app(tester);
              final selection = current.serverSelector!.controller;
              final write = current.themeController!.selectTheme(
                  themeId: RadishThemeId.defaultTheme, accessToken: null);
              await expectLater(selection.onActivate!(_serverB),
                  throwsA(ServerSwitchFailure.busy));
              expect(await preferences.read(activeKey), isNull);
              pending.release.complete();
              await write;
              await selection.onActivate!(_serverB);
              await tester.pumpAndSettle();
              expect(app(tester).themeController!.state.currentTheme,
                  RadishThemeId.defaultTheme);
            }));

    testWidgets(
        'Back and a late browser return cannot interrupt an Android switch',
        (tester) => traffic.run(() async {
              prepare(tester, const Size(390, 844));
              final pending = _PendingAttemptDelete();
              secure = pending;
              await preferences.write(savedKey, jsonEncode(_serverB.toJson()));
              await launch(tester);
              final original = app(tester);
              final state = (await login(tester)).queryParameters['state']!;
              final activate = original.serverSelector!.controller.onActivate!;
              await expectLater(
                  activate(_serverB), throwsA(ServerSwitchFailure.busy));
              await lifecycleEvent(tester, AppLifecycleState.paused);
              await lifecycleEvent(tester, AppLifecycleState.resumed);
              await tester.pumpAndSettle();
              expect(await secure.read(attemptKey), isNotNull);
              await chooseSaved(tester);
              final confirm = find.text('确认切换');
              await tester.ensureVisible(confirm);
              await tester.pumpAndSettle();
              await tester.tap(confirm);
              await tester.pump();
              await tester.binding.handlePopRoute();
              await tester.pump();
              expect(find.text('正在复验并切换…'), findsOneWidget);
              expect(lifecycle, isEmpty);
              expect(await preferences.read(activeKey), isNull);
              traffic.callback = callback(state);
              await traffic.signalCallback(tester);
              await tester.pump();
              expect(traffic.callback, isNotNull);
              pending.release.complete();
              await tester.pumpAndSettle();
              expect(app(tester).serverSelector!.controller.active, _serverB);
              expect(app(tester).sessionController.state.isAnonymous, isTrue);
              expect(traffic.callback, isNull);
              expect(exchanges(), isEmpty);
              expect(await secure.read(attemptKey), isNull);
              await tester.binding.handlePopRoute();
              await tester.pumpAndSettle();
              expect(lifecycle, ['moveTaskToBack']);
            }));

    for (final switchSite in [false, true]) {
      testWidgets(
          'phone recovers after token timeout (switch=$switchSite)',
          (tester) => traffic.run(() async {
                prepare(tester, const Size(390, 844));
                await preferences.write(
                    savedKey, jsonEncode(_serverB.toJson()));
                await launch(tester);
                final initial = await login(tester);
                final body = StreamController<List<int>>();
                traffic.tokenResponse = _Response(body.stream);
                traffic.callback = jsonEncode({
                  'type': 'login',
                  'state': initial.queryParameters['state'],
                  'iss': _serverA.issuer,
                  'code': 'stalled-code',
                });
                await traffic.signalCallback(tester);
                await tester.pump();
                await tester.pump();
                expect(body.hasListener, isTrue);
                expect(find.text('正在完成登录'), findsOneWidget);
                await tester.pump(const Duration(seconds: 15));
                await tester.pumpAndSettle();
                expect(find.textContaining('登录请求超时'), findsOneWidget);
                expect(find.text('重试登录'), findsOneWidget);
                expect(await secure.read(attemptKey), isNull);
                expect(await secure.read(sessionKey), isNull);
                expect(exchanges(), hasLength(1));
                traffic.tokenResponse = null;
                if (switchSite) {
                  await chooseSaved(tester);
                  await tap(tester, find.text('确认切换'));
                  await signIn(tester, _serverB);
                } else {
                  await tap(tester, find.text('重试登录'));
                  await tap(tester, find.text('在当前服务器登录'));
                  final state = traffic.browser.last.queryParameters['state']!;
                  expect(state, isNot(initial.queryParameters['state']));
                  traffic.accessToken = accessToken();
                  traffic.callback = callback(state);
                  await traffic.signalCallback(tester);
                  await tester.pumpAndSettle();
                }
                body.addError(const HttpException('late disconnect'));
                await body.close();
                await tester.pumpAndSettle();
                final site = switchSite ? _serverB : _serverA;
                expect(app(tester).sessionController.state.session?.instance,
                    site);
                expect(exchanges().map((e) => e.$1.origin),
                    [_serverA.origin, site.origin]);
                expect(find.textContaining('登录请求超时'), findsNothing);
                expect(tester.takeException(), isNull);
              }));
    }

    testWidgets(
        'phone switches A to B to A with isolated notifications, recent visits and credentials',
        (tester) => traffic.run(() async {
              prepare(tester, const Size(390, 844));
              traffic.showNotifications = true;
              await preferences.write(savedKey, jsonEncode(_serverB.toJson()));
              await launch(tester);
              await signIn(tester, _serverA);
              final original = app(tester);
              final accountA = original.instanceFollowUps!.forum;
              await accountA.writeRecentProfileUserId('A-only');
              await openComment(tester, _serverA);
              expect(traffic.readInboxes, {_serverA.origin});
              await expectLater(
                  original.serverSelector!.controller.onActivate!(_serverB),
                  throwsA(ServerSwitchFailure.busy));
              await tap(tester, account);
              expect(find.text('服务器选择'), findsNothing);
              await tap(tester, find.text('退出登录'));
              final oldLogout = traffic.browser.last;
              await tap(tester, find.text('论坛'));
              expect(find.text('站点 A 的置顶帖'), findsOneWidget);
              final cache = PaintingBinding.instance.imageCache;
              final avatar = NetworkImage('${_serverA.origin}/avatar/42');
              cache.putIfAbsent(
                  avatar,
                  () => OneFrameImageStreamCompleter(
                      Completer<ImageInfo>().future));
              expect(cache.containsKey(avatar), isTrue);
              await chooseSaved(tester);
              expect(find.byType(AlertDialog), findsOneWidget);
              await tap(tester, find.text('确认切换'));
              expect(cache.containsKey(avatar), isFalse);
              final second = app(tester);
              expect(second.environment.gatewayBaseUrl, _serverB.origin);
              expect(second.sessionController.state.isAnonymous, isTrue);
              expect(second.serverSelector!.controller.active, _serverB);
              expect(jsonDecode((await preferences.read(activeKey))!),
                  _serverB.toJson());
              expect(
                  await second.instanceFollowUps!.forum
                      .readRecentProfileUserId(),
                  isNull);
              await expectLater(
                  original.serverSelector!.controller.onActivate!(_serverA),
                  throwsA(ServerSwitchFailure.stale));
              await tap(tester, find.text('论坛'));
              expect(find.text('站点 B 的置顶帖'), findsOneWidget);
              expect(find.text('站点 A 的置顶帖'), findsNothing);
              traffic.requests.clear();
              await signIn(tester, _serverB);
              traffic.callback = jsonEncode({
                'type': 'logout',
                'state': oldLogout.queryParameters['state']
              });
              await traffic.signalCallback(tester);
              await tester.pumpAndSettle();
              expect(second.sessionController.state.session?.userId, '42');
              expect(
                  await second.instanceFollowUps!.forum
                      .readRecentProfileUserId(),
                  isNull);
              await second.instanceFollowUps!.forum
                  .writeRecentProfileUserId('B-only');
              await openComment(tester, _serverB);
              expect(find.text('站点 B 的置顶帖'), findsOneWidget);
              expect(traffic.readInboxes, {_serverA.origin, _serverB.origin});
              await launch(tester);
              expect(app(tester).sessionController.state.session?.instance,
                  _serverB);
              expect(
                  await app(tester)
                      .instanceFollowUps!
                      .forum
                      .readRecentProfileUserId(),
                  'B-only');
              expect(
                  traffic.requests.every((r) => r.$1.origin == _serverB.origin),
                  isTrue);
              final tokens = traffic.requests
                  .map((r) => r.$2.headers.values['authorization']?.single)
                  .whereType<String>();
              expect(tokens, isNotEmpty);
              expect(tokens, everyElement('Bearer ${traffic.accessToken}'));
              await tap(tester, account);
              await tap(tester, find.text('退出登录'));
              await open(tester);
              await tap(tester, find.text('切回构建服务器'));
              await tap(tester, find.text('确认切换'));
              expect(app(tester).serverSelector!.controller.active, _serverA);
              expect(app(tester).sessionController.state.isAnonymous, isTrue);
              expect(jsonDecode((await preferences.read(savedKey))!),
                  _serverB.toJson());
              traffic.requests.clear();
              await launch(tester);
              expect(
                  traffic.requests.first.$1.path, '/connect/radish-instance');
              await signIn(tester, _serverA);
              await openComment(tester, _serverA, alreadyRead: true);
              expect(
                  traffic.requests.every((r) => r.$1.origin == _serverA.origin),
                  isTrue);
              expect(
                  await app(tester)
                      .instanceFollowUps!
                      .forum
                      .readRecentProfileUserId(),
                  'A-only');
              expect(lifecycle, isEmpty);
            }));

    testWidgets(
        'late notification writes block activation and cannot open a detail after logout',
        (tester) => traffic.run(() async {
              prepare(tester, const Size(800, 960));
              traffic.showNotifications = true;
              traffic.markRead = Completer<void>();
              await launch(tester);
              await signIn(tester, _serverA);
              await notifications(tester);
              await tap(tester, find.text('站点 A 的留言'));
              final current = app(tester);
              expectGroupWrite(_serverA);
              await current.sessionController.clearSession();
              await tester.pumpAndSettle();
              final activate = current.serverSelector!.controller.onActivate!;
              await expectLater(
                  activate(_serverB), throwsA(ServerSwitchFailure.busy));
              expect(await preferences.read(activeKey), isNull);
              traffic.markRead!.complete();
              await tester.pumpAndSettle();
              expect(find.text('帖子详情'), findsNothing);
              expect(find.textContaining('标记已读失败'), findsNothing);
              await activate(_serverB);
              await tester.pumpAndSettle();
              expect(app(tester).serverSelector!.controller.active, _serverB);
              expectGroupWrite(_serverA);
              expect(
                  traffic.business.where((uri) =>
                      uri.path.startsWith('/api/v1/Post/GetById/') ||
                      uri.path == '/api/v1/Comment/GetNavigation'),
                  isEmpty);
            }));

    testWidgets(
        'back and storage failure preserve a phone draft until explicit discard',
        (tester) => traffic.run(() async {
              prepare(tester, const Size(390, 844));
              await preferences.write(savedKey, jsonEncode(_serverB.toJson()));
              await launch(tester);
              final original = app(tester);
              await tap(tester, find.text('论坛'));
              final compose = find.byKey(const Key('forum-open-composer'));
              final hide = find.byKey(const Key('forum-composer-close'));
              await tap(tester, compose);
              await tester.enterText(find.byType(TextField).first, 'A 站未发布的草稿');
              await tap(tester, hide);
              await secure.write(attemptKey, 'pending attempt');
              await secure.write(sessionKey, 'suspended session');
              await chooseSaved(tester);
              expect(find.text('放弃草稿并切换'), findsOneWidget);
              await tester.binding.handlePopRoute();
              await tester.pumpAndSettle();
              expect(find.byType(AlertDialog), findsNothing);
              expect(address, findsOneWidget);
              await close(tester);
              expect(await secure.read(attemptKey), 'pending attempt');
              expect(await secure.read(sessionKey), 'suspended session');
              await chooseSaved(tester);
              preferences.failWrite = true;
              await tap(tester, find.text('放弃草稿并切换'));
              expect(find.textContaining('未能保存切换结果'), findsOneWidget);
              expect(app(tester), same(original));
              expect(await preferences.read(activeKey), isNull);
              expect(await secure.read(attemptKey), isNull);
              expect(await secure.read(sessionKey), isNull);
              await tap(tester, find.text('取消'));
              await close(tester);
              await tap(tester, compose);
              expect(find.text('A 站未发布的草稿'), findsOneWidget);
              await tap(tester, hide);
              preferences.failWrite = false;
              await chooseSaved(tester);
              await tap(tester, find.text('放弃草稿并切换'));
              expect(app(tester).environment.gatewayBaseUrl, _serverB.origin);
              await tap(tester, find.text('论坛'));
              await tap(tester, compose);
              expect(find.text('A 站未发布的草稿'), findsNothing);
            }));

    testWidgets(
        'a failed active site never falls back and recovery checks a changed UUID twice',
        (tester) => traffic.run(() async {
              prepare(tester, const Size(390, 740));
              final old = jsonEncode(_serverB.toJson());
              await preferences.write(activeKey, old);
              await preferences.write(savedKey, old);
              await secure.write(attemptKey, 'old attempt');
              await secure.write(sessionKey, 'suspended session');
              await secure.write(SecureSessionStore.storageKey, 'untouched');
              traffic.identities.remove(_serverB.origin);
              await launch(tester);
              expect(find.text('未能恢复服务器'), findsOneWidget);
              expect(find.byType(RadishApp), findsNothing);
              expect(traffic.requests.single.$1.origin, _serverB.origin);
              final replacement = (
                origin: _serverB.origin,
                instanceId: _serverA.instanceId,
                issuer: _serverB.issuer
              );
              traffic.identities[_serverB.origin] = replacement;
              await tap(tester, find.text('重试连接'));
              expect(find.textContaining('服务器身份已改变'), findsOneWidget);
              await tap(tester, find.text('重新选择服务器'));
              expect(traffic.requests, hasLength(2));
              await tap(tester, find.text('验证地址'));
              expect(find.textContaining('实例 ID 已改变'), findsOneWidget);
              await tap(tester, find.text('确认替换'));
              expect(await preferences.read(activeKey), old);
              await tap(tester, find.text('切换到已保存的服务器'));
              expect(find.textContaining('请核对后再继续'), findsOneWidget);
              traffic.identities[_serverB.origin] = _serverB;
              await tap(tester, find.text('确认切换'));
              expect(
                  find.descendant(
                      of: find.byType(AlertDialog),
                      matching: find.textContaining('服务器身份已改变')),
                  findsOneWidget);
              expect(await secure.read(sessionKey), 'suspended session');
              expect(await secure.read(attemptKey), 'old attempt');
              expect(await preferences.read(activeKey), old);
              await tap(tester, find.text('取消'));
              traffic.identities[_serverB.origin] = replacement;
              await tap(tester, find.text('切换到已保存的服务器'));
              await tap(tester, find.text('确认切换'));
              expect(
                  app(tester).serverSelector!.controller.active, replacement);
              expect(await secure.read(sessionKey), isNull);
              expect(await secure.read(attemptKey), isNull);
              expect(await secure.read(SecureSessionStore.storageKey),
                  'untouched');
              expect(
                  traffic.requests.every((r) => r.$1.origin == _serverB.origin),
                  isTrue);
            }));

    for (final (error, message, size) in [
      (
        const HandshakeException('Connection terminated during handshake'),
        '无法建立安全连接，请确认服务器正在运行，并检查网络、域名和证书后重试。',
        const Size(390, 844),
      ),
      (
        const CertificateException('untrusted'),
        '无法验证服务器证书，请核对域名和证书。',
        const Size(800, 960),
      ),
    ]) {
      testWidgets(
          '${error.runtimeType} during restore, verification and switch preserves both sites and credentials',
          (tester) => traffic.run(() async {
                prepare(tester, size);
                final active = jsonEncode(_serverA.toJson());
                final saved = jsonEncode(_serverB.toJson());
                await preferences.write(activeKey, active);
                await preferences.write(savedKey, saved);
                await secure.write(attemptKey, 'pending');
                await secure.write(sessionKey, 'suspended');

                traffic.discoveryError = error;
                await launch(tester);
                expect(find.text('未能恢复服务器'), findsOneWidget);
                expect(find.text(message), findsOneWidget);
                expect(traffic.requests.single.$1.origin, _serverA.origin);

                await tap(tester, find.text('重新选择服务器'));
                await tap(tester, find.text('验证地址'));
                expect(
                    find.descendant(
                        of: find
                            .byType(size.width < 600 ? BottomSheet : Dialog),
                        matching: find.text(message)),
                    findsOneWidget);
                expect(find.text('确认保存'), findsNothing);
                expect(find.text('切换到已保存的服务器'), findsNothing);

                traffic.discoveryError = null;
                await tap(tester, find.text('重新验证'));
                await tap(tester, find.text('切换到已保存的服务器'));
                traffic.discoveryError = error;
                await tap(tester, find.text('确认切换'));
                expect(
                    find.descendant(
                        of: find.byType(AlertDialog),
                        matching: find.text(message)),
                    findsOneWidget);
                expect(find.byType(RadishApp), findsNothing);
                expect(traffic.browser, isEmpty);
                // 只复验当前站一次，随后在目标站验证、重试、确认切换。
                expect(traffic.requests.map((entry) => entry.$1), [
                  for (final site in [_serverA, _serverB, _serverB, _serverB])
                    Uri.parse('${site.origin}/connect/radish-instance'),
                ]);
                expect(preferences.writes, 2);
                expect(await preferences.read(activeKey), active);
                expect(await preferences.read(savedKey), saved);
                expect(await secure.read(sessionKey), 'suspended');
                expect(await secure.read(attemptKey), 'pending');
              }));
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
      for (final (error, reason) in [
        (
          const HandshakeException('untrusted'),
          InstanceDiscoveryFailure.secureConnectionFailed,
        ),
        (
          const CertificateException('untrusted'),
          InstanceDiscoveryFailure.untrustedCertificate,
        ),
      ]) {
        final client = _Client(_Response.json(document), error: error);
        await HttpOverrides.runZoned(() => selection.verify(_local),
            createHttpClient: (_) => client);
        expect(client.requests.single.path, '/connect/radish-instance');
        expect(selection.failure, reason);
        expect(selection.candidate, isNull);
        expect(await preferences.read(savedKey), isNull);
      }
    });

    testWidgets(
        'phone saves anonymously, restarts locally and still logs in at the build site',
        (tester) => traffic.run(() async {
              prepare(tester, const Size(390, 844));
              await secure.write(
                  SecureSessionStore.storageKey, 'other session');
              await secure.write(
                  SecureAuthorizationAttemptStore.storageKey, 'other attempt');
              await launch(tester);
              expect(app(tester).sessionController.verifyInstance, isNotNull);
              expect(app(tester).instanceFollowUps, isNotNull);
              expect(
                  app(tester).serverSelector!.controller.onActivate, isNotNull);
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
              expect(find.text('切换到已保存的服务器'), findsOneWidget);
              expect(await preferences.read(activeKey), isNull);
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
              expect(find.text('切换到已保存的服务器'), findsNothing);
              expect(find.text('切回构建服务器'), findsNothing);
              await close(tester);
              await tap(tester, account);
              await tap(tester, find.text('登录').last);
              expect(traffic.browser, isEmpty);
              expect(await secure.read(attemptKey), isNull);
              expect(
                  traffic.requests
                      .where((r) => r.$1.path.startsWith('/connect/')),
                  isEmpty);
              await tap(tester, find.text('在当前服务器登录'));
              expect(traffic.browser.single.origin, _serverA.origin);
              expect(traffic.browser.single.path, '/connect/authorize');
              expect(
                  traffic.requests.every((r) => r.$1.origin == _serverA.origin),
                  isTrue);
              expect(app(tester).authController.state.isOpeningLogin, isTrue);
              final record =
                  jsonDecode((await secure.read(attemptKey))!) as Map;
              expect(record['instance'], _serverA.toJson());
              expect(record['state'],
                  traffic.browser.single.queryParameters['state']);
              expect(
                  traffic
                      .browser.single.queryParameters['code_challenge_method'],
                  'S256');
              expect(
                  traffic.browser.single.queryParameters
                      .containsKey('code_verifier'),
                  isFalse);
              expect(await secure.read(SecureSessionStore.storageKey),
                  'other session');
              expect(
                  await secure.read(SecureAuthorizationAttemptStore.storageKey),
                  'other attempt');
              expect(await preferences.read(activeKey), isNull);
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
        'unbound v1 credentials and legacy follow-ups stay untouched',
        (tester) => traffic.run(() async {
              prepare(tester, const Size(390, 844));
              final previous = jsonEncode(AuthSession(
                accessToken: 'v1-access',
                refreshToken: 'v1-refresh',
                userId: '42',
                expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
              ).toJson());
              await secure.write(SecureSessionStore.storageKey, previous);
              await secure.write(
                  SecureAuthorizationAttemptStore.storageKey, 'v1-attempt');
              const recent = 'radish.profile.recent_user_id.v1';
              await preferences.write(recent, 'old-profile');
              await launch(tester);
              final current = app(tester);
              expect(current.sessionController.state.isAnonymous, isTrue);
              expect(
                  await current.instanceFollowUps!.forum
                      .readRecentProfileUserId(),
                  isNull);
              expect(
                  traffic.requests.any(
                      (r) => r.$2.headers.values.containsKey('authorization')),
                  isFalse);
              await lifecycleEvent(tester, AppLifecycleState.paused);
              await lifecycleEvent(tester, AppLifecycleState.resumed);
              await tester.pumpAndSettle();
              final authorize = await login(tester);
              final state = authorize.queryParameters['state']!;
              traffic.accessToken = accessToken();
              traffic.callback = callback(state);
              await traffic.signalCallback(tester);
              await tester.pumpAndSettle();
              expect(
                  current.sessionController.state.session?.instance, _serverA);
              expect(
                  await current.instanceFollowUps!.forum
                      .readRecentProfileUserId(),
                  isNull);
              await current.instanceFollowUps!.forum
                  .writeRecentProfileUserId('new-profile');
              await tap(tester, account);
              expect(find.text(_serverA.origin), findsOneWidget);
              expect(find.text('服务器选择'), findsNothing);
              await tap(tester, find.text('退出登录'));
              expect(current.sessionController.state.isAnonymous, isTrue);
              expect(
                  await current.instanceFollowUps!.forum
                      .readRecentProfileUserId(),
                  isNull);
              expect(await preferences.read(recent), 'old-profile');
              expect(
                  await secure.read(SecureSessionStore.storageKey), previous);
              expect(
                  await secure.read(SecureAuthorizationAttemptStore.storageKey),
                  'v1-attempt');
              expect(await secure.read(sessionKey), isNull);
              expect(await secure.read(attemptKey), isNull);
              final logout = traffic.browser.last;
              expect(logout.path, '/connect/endsession');
              expect(logout.queryParameters['state'], isNotEmpty);
              for (final value in ['old', logout.queryParameters['state']!]) {
                traffic.callback =
                    jsonEncode({'type': 'logout', 'state': value});
                await traffic.signalCallback(tester);
                await tester.pumpAndSettle();
                expect(await secure.read(sessionKey), isNull);
              }
            }));

    testWidgets(
        'no discovery means no browser, attempt or silent candidate fallback',
        (tester) => traffic.run(() async {
              prepare(tester, const Size(390, 844));
              traffic.identities.remove(_serverA.origin);
              await preferences.write(savedKey, jsonEncode(_serverB.toJson()));
              await launch(tester);
              await tap(tester, account);
              await tap(tester, find.text('登录').last);
              await close(tester);
              expect(
                  traffic.requests
                      .where((r) => r.$1.path.startsWith('/connect/')),
                  isEmpty);
              await tap(tester, account);
              await tap(tester, find.text('登录').last);
              await tap(tester, find.text('在当前服务器登录'));
              expect(app(tester).authController.state.lastErrorMessage,
                  contains('无法验证当前服务器'));
              expect(traffic.browser, isEmpty);
              expect(await secure.read(attemptKey), isNull);
              expect(
                  traffic.requests.every((r) => r.$1.origin == _serverA.origin),
                  isTrue);
            }));

    testWidgets(
        'cold login checks state and issuer before exchanging once, then restores only the same site',
        (tester) => traffic.run(() async {
              prepare(tester, const Size(800, 920));
              await preferences.write(savedKey, jsonEncode(_serverB.toJson()));
              await launch(tester);
              final authorize = await login(tester);
              final state = authorize.queryParameters['state']!;
              final stored = await secure.read(attemptKey);
              traffic.accessToken = accessToken();
              traffic.callback = callback(state, issuer: _serverB.issuer);
              await launch(tester);
              expect(exchanges(), isEmpty);
              expect(await secure.read(attemptKey), stored);
              traffic.callback = callback('wrong');
              await traffic.signalCallback(tester);
              await tester.pumpAndSettle();
              expect(exchanges(), isEmpty);
              expect(await secure.read(attemptKey), stored);
              traffic.callback = callback(state);
              await launch(tester);
              expect(exchanges().single.$1.origin, _serverA.origin);
              expect(exchanges().single.$2.followRedirects, isFalse);
              expect(await secure.read(attemptKey), isNull);
              expect(app(tester).sessionController.state.session?.instance,
                  _serverA);
              final session = await secure.read(sessionKey);
              expect(session, isNotNull);
              traffic.callback = callback(state);
              await traffic.signalCallback(tester);
              await tester.pumpAndSettle();
              expect(traffic.callback, isNull);
              expect(exchanges().length, 1);
              await launch(tester);
              expect(app(tester).sessionController.state.session?.userId, '42');
              expect(
                  traffic.requests.any((r) =>
                      r.$2.headers.values['authorization']?.single ==
                      'Bearer ${traffic.accessToken}'),
                  isTrue);
              expect(
                  traffic.requests.every((r) => r.$1.origin == _serverA.origin),
                  isTrue);
              traffic.requests.clear();
              traffic.identities[_serverA.origin] = (
                origin: _serverA.origin,
                instanceId: _serverB.instanceId,
                issuer: _serverA.issuer
              );
              await launch(tester);
              expect(app(tester).sessionController.state.isAnonymous, isTrue);
              expect(await secure.read(sessionKey), session);
              expect(
                  traffic.requests.any(
                      (r) => r.$2.headers.values.containsKey('authorization')),
                  isFalse);
              expect(exchanges(), isEmpty);
            }));

    testWidgets(
        'expired credentials refresh only after the build site is verified',
        (tester) => traffic.run(() async {
              prepare(tester, const Size(390, 844));
              final expired = AuthSession(
                accessToken: 'expired',
                refreshToken: 'private-refresh',
                userId: '42',
                expiresAt:
                    DateTime.now().toUtc().subtract(const Duration(hours: 1)),
                instance: _serverA,
              );
              final store =
                  SecureSessionStore(secureValues: secure, instanceBound: true);
              await store.write(expired);
              await preferences.write(savedKey, jsonEncode(_serverB.toJson()));
              traffic.accessToken = accessToken();
              await launch(tester);
              final authRequests = traffic.requests
                  .where((r) => r.$1.path.startsWith('/connect/'));
              expect(authRequests.map((r) => r.$1.path),
                  ['/connect/radish-instance', '/connect/token']);
              expect(
                  authRequests.every((r) =>
                      r.$1.origin == _serverA.origin && !r.$2.followRedirects),
                  isTrue);
              expect((await store.read())?.accessToken, traffic.accessToken);
              expect((await store.read())?.instance, _serverA);
              expect(
                  app(tester).sessionController.state.isAuthenticated, isTrue);
              expect(traffic.browser, isEmpty);
              await store.write(expired.copyWith(instance: _serverB));
              traffic.requests.clear();
              await launch(tester);
              expect(app(tester).sessionController.state.isAnonymous, isTrue);
              expect((await store.read())?.instance, _serverB);
              expect(exchanges(), isEmpty);
              expect(
                  traffic.requests.every((r) =>
                      r.$1.origin == _serverA.origin &&
                      !r.$2.headers.values.containsKey('authorization')),
                  isTrue);
            }));

    testWidgets(
        'foreground signal and resume consume cancellation only for the matching attempt',
        (tester) => traffic.run(() async {
              prepare(tester, const Size(390, 844));
              await launch(tester);
              final state = (await login(tester)).queryParameters['state']!;
              traffic.callback = callback(state,
                  issuer: _serverB.issuer, error: 'access_denied');
              await traffic.signalCallback(tester);
              await tester.pumpAndSettle();
              expect(await secure.read(attemptKey), isNotNull);
              await lifecycleEvent(tester, AppLifecycleState.paused);
              traffic.callback = callback(state, error: 'access_denied');
              await lifecycleEvent(tester, AppLifecycleState.resumed);
              await traffic.signalCallback(tester);
              await tester.pumpAndSettle();
              expect(app(tester).authController.state.lastErrorMessage,
                  contains('取消登录'));
              expect(await secure.read(attemptKey), isNull);
              expect(exchanges(), isEmpty);
            }));
  });
}
