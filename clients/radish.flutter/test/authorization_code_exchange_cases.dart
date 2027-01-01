part of 'native_instance_discovery_test.dart';

void registerAuthorizationCodeExchangeCases() {
  group('authorization code exchange', () {
    const environment = AppEnvironment.development();
    const deadline = Duration(seconds: 15);

    Future<AuthSession> exchange(_Client client, {bool bound = true}) {
      final service = HttpAuthorizationCodeExchangeService(
        environment: environment,
        instanceBound: bound,
      );
      return HttpOverrides.runZoned(
        () => service.redeemAuthorizationCode(
          code: 'test-code',
          redirectUri: environment.nativeOidcRedirectUri,
          codeVerifier: 'test-verifier',
        ),
        createHttpClient: (_) => client,
      );
    }

    Future<String?> failureMessage(_Client client, {bool bound = true}) async {
      try {
        await exchange(client, bound: bound);
        return null;
      } on AuthorizationCodeExchangeException catch (error) {
        return error.message;
      }
    }

    testWidgets('a late connection never receives credentials', (tester) async {
      final client = _DelayedTokenClient(_Response.text('{}'));
      final result = failureMessage(client);
      await tester.pump(deadline);
      expect(client.forceClosed, isTrue);
      expect(await result, contains('超时'));
      expect(client.connectionTimeout, deadline);
      client.connected.complete();
      await tester.pump();
      expect(client.outgoing.writes, 0);
      expect(client.requests, hasLength(1));
    });

    testWidgets('a fixed server also times out waiting for response headers',
        (tester) async {
      final client = _DelayedTokenClient(_Response.text('{}'));
      client.connected.complete();
      final result = failureMessage(client, bound: false);
      await tester.pump();
      expect(client.outgoing.writes, 1);
      await tester.pump(deadline);
      expect(client.forceClosed, isTrue);
      expect(await result, contains('超时'));
      client.outgoing.headersReady.completeError(const HttpException('late'));
      await tester.pump();
      expect(client.requests, hasLength(1));
    });

    testWidgets(
        'one deadline releases login and switching after a partial body',
        (tester) async {
      final store = InMemorySessionStore();
      final sessions = SessionController(
        sessionStore: store,
        refreshService: const SessionRefreshService(environment: environment),
        verifyInstance: () async => _serverA,
      );
      final gateway = InMemoryNativeAuthGateway();
      final auth = NativeAuthController(
        environment: environment,
        sessionController: sessions,
        gateway: gateway,
        confirmLogin: () async => true,
        exchangeService: const HttpAuthorizationCodeExchangeService(
          environment: environment,
          instanceBound: true,
        ),
      );
      addTearDown(sessions.dispose);
      addTearDown(auth.dispose);
      Future<void> callback(String state, String code, _Client client) {
        gateway.setPendingCallback(NativeAuthCallbackPayload(
          type: NativeAuthCallbackType.login,
          state: state,
          code: code,
          issuer: _serverA.issuer,
        ));
        return HttpOverrides.runZoned(auth.consumePendingCallback,
            createHttpClient: (_) => client);
      }

      String reply(String user) {
        final claims = base64Url.encode(utf8.encode(jsonEncode({
          'sub': user,
          'exp': DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600,
        })));
        return jsonEncode({
          'access_token': 'test.$claims.local',
          'refresh_token': 'test-refresh',
        });
      }

      await sessions.restore();
      await auth.startLogin(returnContext: {'page': 'old'});
      final oldState = gateway.lastAuthorizeUri!.queryParameters['state']!;
      final body = StreamController<List<int>>();
      final stalled = _DelayedTokenClient(_Response(body.stream));
      final pending = callback(oldState, 'old', stalled);
      await tester.pump();
      expect(await gateway.readAuthorizationAttempt(), isNull);
      expect(auth.state.isRedeemingCode, isTrue);
      expect(auth.beginServerSwitch(), isFalse);
      await tester.pump(const Duration(seconds: 7));
      stalled.connected.complete();
      await tester.pump();
      expect(stalled.outgoing.followRedirects, isFalse);
      await tester.pump(const Duration(seconds: 5));
      stalled.outgoing.headersReady.complete();
      await tester.pump();
      expect(body.hasListener, isTrue);
      final bytes = utf8.encode(reply('old'));
      body.add(bytes.sublist(0, 4));
      await tester.pump(const Duration(seconds: 2));
      expect(auth.state.isRedeemingCode, isTrue);
      expect(stalled.forceClosed, isFalse);
      await tester.pump(const Duration(seconds: 1));
      expect(auth.state.isIdle, isTrue);
      await pending;
      expect(auth.state.lastErrorMessage, contains('超时'));
      expect(auth.state.lastErrorMessage, contains('重新登录'));
      expect(auth.pageLogin, isNull);
      expect(stalled.forceClosed, isTrue);
      expect(sessions.state.isAnonymous, isTrue);
      expect(await store.read(), isNull);
      expect(sessions.takeLoginReturn(), isNull);
      expect(auth.beginServerSwitch(), isTrue);
      auth.cancelServerSwitch();

      await auth.startLogin(returnContext: {'page': 'new'});
      final newState = gateway.lastAuthorizeUri!.queryParameters['state']!;
      expect(newState, isNot(oldState));
      final fresh = _Client(_Response.text(reply('new')));
      await callback(oldState, 'old', stalled);
      expect((await gateway.readAuthorizationAttempt())?.state, newState);
      await callback(newState, 'new', fresh);
      expect((await store.read())?.userId, 'new');
      body.add(bytes.sublist(4));
      await body.close();
      await tester.pump();
      expect(stalled.requests, hasLength(1));
      expect(stalled.outgoing.writes, 1);
      expect(fresh.requests, hasLength(1));
      expect(fresh.forceClosed, isTrue);
      expect((await store.read())?.userId, 'new');
      expect((await store.read())?.instance, _serverA);
      expect(sessions.takeLoginReturn(), {'page': 'new'});
      expect(auth.state.lastErrorMessage, isNull);
    });

    test('transport errors are actionable and never echo server details',
        () async {
      for (final error in const [
        SocketException('test-code'),
        HandshakeException('test-code'),
        HttpException('test-code'),
      ]) {
        final client = _Client(_Response(Stream.error(error)));
        expect(await failureMessage(client),
            allOf(contains('重新登录'), isNot(contains('test-code'))));
        expect(client.forceClosed, isTrue);
        expect(client.requests, hasLength(1));
      }
    });
  });
}

class _DelayedTokenClient extends _Client {
  _DelayedTokenClient(super.response)
      : outgoing = _DelayedTokenRequest(response);

  final connected = Completer<void>();
  final _DelayedTokenRequest outgoing;

  @override
  Future<HttpClientRequest> postUrl(Uri url) async {
    requests.add(url);
    await connected.future;
    return outgoing;
  }
}

class _DelayedTokenRequest extends _Request {
  _DelayedTokenRequest(super.response);

  final headersReady = Completer<void>();
  int writes = 0;

  @override
  void write(Object? object) => writes++;

  @override
  Future<HttpClientResponse> close() async {
    await headersReady.future;
    return response;
  }
}
