part of 'native_instance_discovery_test.dart';

void registerInstanceRefreshCases(Map<String, dynamic> document) {
  group('bound session refresh', () {
    final now = DateTime.utc(2026, 12, 12, 10);
    final stored = AuthSession(
      instance: _serverA,
      accessToken: 'first-access',
      refreshToken: 'first-refresh',
      userId: '42',
      expiresAt: now.add(const Duration(minutes: 1)),
    );
    final claims = base64Url.encode(utf8.encode(jsonEncode({
      'sub': '42',
      'exp': now.millisecondsSinceEpoch ~/ 1000 + 300,
    })));
    final token = 'test.$claims.rotated';
    final reply = utf8.encode(jsonEncode({
      'access_token': token,
      'refresh_token': 'next-refresh',
    }));
    final uri =
        Uri.parse('${_serverA.origin}/api/v1/Notification/GetNotificationList');
    final discovery = NativeInstanceDiscovery(
      _development.environment,
      expected: _serverA,
    );

    _Client verifyServer() => _Client(_Response.json({
          ...document,
          'voInstanceId': _serverA.instanceId,
          'voIssuer': _serverA.issuer,
        }));
    late SecureSessionStore store;
    late SessionController sessions;
    late InstanceRequestScope requests;
    late HttpRadishApiClient client;
    late DateTime current;
    // 在测试本身的时钟环境里建立存储写入队列。
    void prepare() {
      current = now;
      store = SecureSessionStore(
          secureValues: InMemorySecureValueStore(), instanceBound: true);
      sessions = SessionController(
        sessionStore: store,
        refreshService:
            SessionRefreshService(environment: discovery.environment),
        verifyInstance: discovery.verifyCurrent,
        utcNow: () => current,
      );
      requests = InstanceRequestScope();
      client = HttpRadishApiClient(
        environment: discovery.environment,
        sessionEpoch: () => sessions.sessionEpoch,
        bearerTokenResolver: sessions.resolveAccessToken,
        requestScope: requests,
      );
      addTearDown(requests.retire);
      addTearDown(sessions.dispose);
    }

    Future<T> send<T>(List<_Client> plan, Future<T> Function() action) {
      final pending = [...plan];
      return HttpOverrides.runZoned(action,
          createHttpClient: (_) => pending.isEmpty
              ? fail('unexpected extra HTTP request')
              : pending.removeAt(0));
    }

    for (final invalid in [true, false]) {
      test(
          'restore revalidates before a failed token request (invalid=$invalid)',
          () async {
        prepare();
        current = stored.expiresAt;
        await store.write(stored);
        final discoveryClient = verifyServer();
        final refreshClient = _Client(_Response.text(
            invalid ? '{"error":"invalid_grant"}' : '{"error":"server_error"}',
            status: invalid ? 400 : 503));
        await send([discoveryClient, refreshClient], sessions.restore);
        expect(
            discoveryClient.requests.single.path, '/connect/radish-instance');
        expect(refreshClient.requests.single.path, '/connect/token');
        expect(sessions.state.isAnonymous, isTrue);
        expect(sessions.canSwitchServer, isTrue);
        expect(sessions.state.lastErrorMessage, isNotEmpty);
        expect((await store.read())?.refreshToken,
            invalid ? null : 'first-refresh');
      });
    }

    testWidgets('a stalled response expires once, then late data is ignored',
        (tester) async {
      prepare();
      current = stored.expiresAt;
      await store.write(stored);
      final body = StreamController<List<int>>();
      final refresh = _Client(_Response(body.stream));
      final restoring = send([verifyServer(), refresh], sessions.restore);
      await tester.pump();
      expect(body.hasListener, isTrue);
      expect(refresh.connectionTimeout, const Duration(seconds: 15));
      await tester.pump(const Duration(seconds: 14));
      expect(sessions.state.isRestoring, isTrue);
      expect(sessions.state.waitingForKeychain, isFalse);
      expect(refresh.forceClosed, isFalse);
      body.add(reply.take(2).toList());
      await tester.pump(const Duration(seconds: 1));
      expect(refresh.forceClosed, isTrue);
      await restoring;
      expect(sessions.state.isAnonymous, isTrue);
      expect(sessions.canSwitchServer, isTrue);
      expect((await store.read())?.accessToken, 'first-access');
      await sessions.setSession(stored.copyWith(
        accessToken: 'other',
        expiresAt: current.add(const Duration(minutes: 5)),
      ));
      body.add(reply.skip(2).toList());
      await body.close();
      await tester.pump();
      expect(sessions.state.session?.accessToken, 'other');
      expect((await store.read())?.accessToken, 'other');
    });

    test('two 401s share one verification and retry with the rotated token',
        () async {
      prepare();
      await sessions.setSession(stored);
      final denied =
          List.generate(2, (_) => _Client(_Response.text('', status: 401)));
      final discoveryClient = verifyServer();
      final refresh = _Client(_Response(Stream.value(reply)));
      final retried = List.generate(
          2,
          (_) => _Client(_Response.json({
                'isSuccess': true,
                'data': 'ok',
              })));
      Future<String> read() => client.get(
          uri: uri,
          bearerToken: stored.accessToken,
          decode: (value) => value as String);
      final results = await send(
        [...denied, discoveryClient, refresh, ...retried],
        () => Future.wait([read(), read()]),
      );
      expect(results, ['ok', 'ok']);
      for (final request in [...denied, ...retried]) {
        expect(request.requests, [uri]);
        expect(request.request.headers.values['authorization'], [
          'Bearer ${denied.contains(request) ? stored.accessToken : token}'
        ]);
        expect(request.request.followRedirects, isFalse);
      }
      expect(discoveryClient.requests.single.path, '/connect/radish-instance');
      expect(refresh.requests.single.path, '/connect/token');
      expect((await store.read())?.refreshToken, 'next-refresh');
      expect(sessions.state.session?.instance, _serverA);
    });

    for (final invalid in [false, true]) {
      test('logout during a real 401 refresh prevents retry (invalid=$invalid)',
          () async {
        prepare();
        await sessions.setSession(stored);
        final started = Completer<void>();
        final body = StreamController<List<int>>(onListen: started.complete);
        final refresh =
            _Client(_Response(body.stream, statusCode: invalid ? 400 : 200));
        final first = _Client(_Response.text('', status: 401));
        final result = send(
            [first, verifyServer(), refresh],
            () => client.post(
                uri: Uri.parse('${_serverA.origin}/api/v1/Comment/Create'),
                body: {'content': 'test'},
                bearerToken: stored.accessToken,
                decode: (_) => fail('late response')));
        await started.future;
        await sessions.clearSession();
        expect(sessions.canSwitchServer, isFalse);
        expect(requests.beginSwitch(), isFalse);
        await sessions
            .setSession(stored.copyWith(accessToken: 'another-login'));
        final check =
            expectLater(result, throwsA(isA<RadishApiClientException>()));
        body.add(invalid ? utf8.encode('{"error":"invalid_grant"}') : reply);
        await body.close();
        await check;
        expect(sessions.state.session?.accessToken, 'another-login');
        expect((await store.read())?.accessToken, 'another-login');
        expect(requests.beginSwitch(), isTrue);
        requests.cancelSwitch();
        await sessions.clearSession();
        expect(sessions.canSwitchServer, isTrue);
      });
    }
  });
}
