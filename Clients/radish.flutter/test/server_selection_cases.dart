part of 'native_instance_discovery_test.dart';

class _FailingPreferences extends InMemoryStringPreferenceStore {
  bool failRead = false;
  bool wrongType = false;
  bool failWrite = false;
  int writes = 0;

  @override
  Future<String?> read(String key) async {
    if (failRead) throw Exception('read');
    if (wrongType) throw TypeError();
    return super.read(key);
  }

  @override
  Future<void> write(String key, String value) async {
    if (failWrite) throw Exception('write');
    writes++;
    await super.write(key, value);
  }
}

void registerServerSelectionCases(Map<String, dynamic> document) {
  const key = ServerSelectionController.storageKey;
  const changedId = 'd2dcfb60-dcf5-4019-bf75-13e6e435fea4';
  final saved = {
    'origin': _local,
    'instanceId': document['voInstanceId'],
    'issuer': document['voIssuer'],
  };
  final changed = {...document, 'voInstanceId': changedId};
  late _FailingPreferences store;
  late ServerSelectionController controller;

  Future<void> withResponse(_Response response, Future<void> Function() run) {
    return HttpOverrides.runZoned(run,
        createHttpClient: (_) => _Client(response));
  }

  group('macOS server selection', () {
    setUp(() {
      store = _FailingPreferences();
      controller = ServerSelectionController(
        discovery: _development,
        preferences: store,
      );
    });
    tearDown(() => controller.dispose());

    test('a non-string preference requires a new explicit selection', () async {
      store.wrongType = true;
      await controller.restore();
      expect(controller.damaged, isTrue);
      expect(controller.locked, isFalse);
      expect(controller.saved, isNull);
      expect(store.writes, 0);
    });

    test('confirmation is required and only the identity is saved once',
        () async {
      await controller.restore();
      await withResponse(_Response.json(document),
          () => controller.verify(' HTTPS://LOCALHOST:5443/ '));
      expect(controller.status, ServerSelectionStatus.awaitingConfirmation);
      expect(controller.candidate?.origin, _local);
      expect(await store.read(key), isNull);
      await Future.wait([controller.save(), controller.save()]);
      expect(store.writes, 1);
      expect(jsonDecode((await store.read(key))!), saved);
      expect(controller.status, ServerSelectionStatus.verified);
      expect(controller.currentServer, 'https://localhost:5000');
    });

    test('cold start checks exactly the saved origin without rewriting it',
        () async {
      await store.write(key, jsonEncode(saved));
      final client = _Client(_Response.json(document));
      await HttpOverrides.runZoned(controller.restore,
          createHttpClient: (_) => client);
      await controller.restore();
      expect(client.requests, [Uri.parse('$_local/connect/radish-instance')]);
      expect(controller.status, ServerSelectionStatus.verified);
      expect(controller.candidate, isNull);
      expect(store.writes, 1);
    });

    test(
        'offline restore and a changed identity never silently replace the previous selection',
        () async {
      await store.write(key, jsonEncode(saved));
      await withResponse(_Response.text('', status: 503), controller.restore);
      expect(controller.failure, InstanceDiscoveryFailure.unavailable);
      expect(controller.saved?.origin, _local);
      await withResponse(
          _Response.json(changed), () => controller.verify(_local));
      expect(controller.candidate?.instanceId, changedId);
      expect(controller.status, ServerSelectionStatus.awaitingConfirmation);
      store.failWrite = true;
      await controller.save();
      expect(controller.status, ServerSelectionStatus.saveFailed);
      expect(controller.saved?.instanceId, saved['instanceId']);
      expect(jsonDecode((await store.read(key))!), saved);
      store.failWrite = false;
      await controller.save();
      expect(controller.saved?.instanceId, changedId);
      expect(controller.candidate, isNull);
    });

    test(
        'bad storage is never used for network requests or automatically deleted',
        () async {
      store.failRead = true;
      await controller.restore();
      expect(controller.status, ServerSelectionStatus.readFailed);
      store.failRead = false;
      final bad =
          jsonEncode({...saved, 'issuer': 'https://other.radishx.com/'});
      await store.write(key, bad);
      await HttpOverrides.runZoned(controller.restore,
          createHttpClient: (_) =>
              fail('corrupt data must not trigger discovery'));
      expect(controller.damaged, isTrue);
      expect(controller.saved, isNull);
      expect(await store.read(key), bad);
      await withResponse(
          _Response.json(document), () => controller.verify(_local));
      await controller.save();
      expect(controller.damaged, isFalse);
    });

    test(
        'an edited address invalidates a successful check and any late completion',
        () async {
      await controller.restore();
      final body = Completer<List<int>>();
      final slow = withResponse(_Response(Stream.fromFuture(body.future)),
          () => controller.verify(_local));
      controller.discardCandidate();
      await withResponse(
          _Response.json(changed), () => controller.verify(_local));
      body.complete(utf8.encode(jsonEncode(document)));
      await slow;
      expect(controller.candidate?.instanceId, changedId);
      controller.discardCandidate();
      await controller.save();
      expect(store.writes, 0);
    });

    Future<ServerSelector> render(
        WidgetTester tester, Size size, RadishThemeId theme) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final selector = ServerSelector(controller);
      await tester.pumpWidget(MaterialApp(
        navigatorKey: selector.navigatorKey,
        theme: buildRadishTheme(theme),
        home: const Scaffold(),
      ));
      return selector;
    }

    for (final theme in RadishThemeId.values) {
      for (final width in [390.0, 800.0, 1200.0]) {
        testWidgets(
            'shows active host and requires a deliberate login at $width in ${theme.name}',
            (tester) async {
          await controller.restore();
          final selector = await render(tester, Size(width, 620), theme);
          final pending = selector.confirmLogin();
          await tester.pumpAndSettle();
          expect(
              find.byType(width < 600 ? BottomSheet : Dialog), findsOneWidget);
          expect(find.text('https://localhost:5000'), findsOneWidget);
          expect(find.text('暂未开放'), findsOneWidget);
          expect(await selector.confirmLogin(), isFalse);
          await tester.tap(find.text('在当前服务器登录'));
          await tester.pumpAndSettle();
          expect(await pending, isTrue);
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets(
        'settings can verify, edit, retry and save without starting login',
        (tester) async {
      await controller.restore();
      final selector =
          await render(tester, const Size(800, 740), RadishThemeId.guofeng);
      final open = selector.openSettings();
      await tester.pumpAndSettle();
      expect(find.text('在当前服务器登录'), findsNothing);
      final field = find.byKey(const Key('server-address'));
      await tester.enterText(field, 'http://localhost');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.textContaining('请输入完整的 HTTPS'), findsOneWidget);
      await tester.enterText(field, _local);
      await tester.pumpAndSettle();
      await withResponse(_Response.json(document), () async {
        await tester.tap(find.text('验证地址'));
        await tester.pumpAndSettle();
      });
      expect(find.text('确认保存'), findsOneWidget);
      expect(store.writes, 0);
      await tester.enterText(field, 'https://localhost:5444');
      await tester.pumpAndSettle();
      expect(find.text('确认保存'), findsNothing);
      await tester.enterText(field, _local);
      await tester.pumpAndSettle();
      await withResponse(_Response.json(document), () async {
        await tester.tap(find.text('验证地址'));
        await tester.pumpAndSettle();
      });
      await tester.ensureVisible(find.text('确认保存'));
      await tester.tap(find.text('确认保存'));
      await tester.pumpAndSettle();
      expect(find.text('本机已保存'), findsOneWidget);
      await tester.enterText(field, '');
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(field).controller!.text, isEmpty);
      expect(controller.saved?.origin, _local);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('服务器选择'), findsNothing);
      await open;
      expect(jsonDecode((await store.read(key))!), saved);
    });

    testWidgets(
        'a long address wraps and stays reviewable with a narrow keyboard inset',
        (tester) async {
      final origin = 'https://${'very-long-name.' * 12}radishx.com';
      await store.write(
          key, jsonEncode({...saved, 'origin': origin, 'issuer': '$origin/'}));
      await withResponse(_Response.json({...document, 'voIssuer': '$origin/'}),
          controller.restore);
      final selector =
          await render(tester, const Size(360, 620), RadishThemeId.sakura);
      tester.view.viewInsets = const FakeViewPadding(bottom: 210);
      addTearDown(tester.view.resetViewInsets);
      final open = selector.openSettings();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('重新验证'));
      await tester.pumpAndSettle();
      expect(find.text('重新验证').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('服务器选择'), findsNothing);
      await open;
    });

    testWidgets(
        'shows both identities after a cold-start mismatch and dismisses safely',
        (tester) async {
      await store.write(key, jsonEncode(saved));
      await withResponse(_Response.json(changed), controller.restore);
      final selector =
          await render(tester, const Size(390, 510), RadishThemeId.darkNight);
      final open = selector.openSettings();
      await tester.pumpAndSettle();
      expect(find.textContaining('实例 ID 已改变'), findsOneWidget);
      expect(find.textContaining(changedId), findsOneWidget);
      expect(find.textContaining(document['voInstanceId'] as String),
          findsOneWidget);
      await tester.ensureVisible(find.text('确认替换'));
      await tester.pumpAndSettle();
      expect(find.text('确认替换').hitTestable(), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('服务器选择'), findsNothing);
      await open;
      expect(controller.candidate, isNull);
      expect(controller.saved?.instanceId, saved['instanceId']);
      expect(store.writes, 1);
    });
  });
}
