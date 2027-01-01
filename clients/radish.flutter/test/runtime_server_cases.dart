part of 'native_instance_discovery_test.dart';

const _serverA = (
  origin: 'https://localhost:5000',
  instanceId: 'bb9ee1f6-9d25-4bc0-8846-5579c2321411',
  issuer: 'https://localhost:5000/',
);
const _serverB = (
  origin: 'https://community.radishx.com',
  instanceId: '25e7ac28-4a75-49d0-b6ba-757b8fe61aad',
  issuer: 'https://community.radishx.com/',
);

const _inboxPath = '/api/v1/Notification/GetInbox';
const _markInboxPath = '/api/v1/Notification/MarkInboxGroupsAsRead';
// 两站的分组与帖子内部编号刻意相同，公开 ID 和定位评论按站点区分。
const _inboxGroupId = '2042219067430928385';
const _inboxPostId = '900000000000000001';
const _targetA = (
  publicId: 'pst_019b46f987d47a529cc991b8fef98834',
  commentId: '2042219067430928997',
);
const _targetB = (
  publicId: 'pst_019b46f987d47a529cc991b877dec837',
  commentId: '2042219067430928999',
);

Map<String, Object> _inboxSummary(bool read) => {
      'voRevision': read ? '102' : '101',
      'voUnreadGroupCount': read ? '0' : '1',
      'voUnreadOccurrenceCount': read ? '0' : '1',
      'voUnreadGroupCountByCategory': {'Discussion': read ? '0' : '1'},
      'voLastChangedAtUtc': '2026-12-17T08:30:00Z',
    };

Map<String, Object> _emptyInboxResponse() => {
      'isSuccess': true,
      'responseData': {'voItems': [], 'voSummary': _inboxSummary(true)},
    };

/// 只用内存 HTTP 替身跑真实的启动装配、路由和业务仓库。
class _ServerTraffic {
  _ServerTraffic(this.document);

  final Map<String, dynamic> document;
  final identities = {_serverA.origin: _serverA, _serverB.origin: _serverB};
  Exception? discoveryError;
  final requests = <(Uri, _Request)>[];
  final browser = <Uri>[];
  String? callback;
  int callbackReads = 0;
  String? accessToken;
  _Response? tokenResponse;
  bool showNotifications = false;
  final readInboxes = <String>{};
  Completer<void>? markRead;
  Iterable<Uri> get business => requests
      .map((entry) => entry.$1)
      .where((uri) => uri.path.startsWith('/api/'));

  Future<T> run<T>(Future<T> Function() action) =>
      HttpOverrides.runZoned(action,
          createHttpClient: (_) => _RuntimeClient(this));

  static const _authChannel = MethodChannel('radish.flutter/native_auth');

  Future<void> signalCallback(WidgetTester tester) async {
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      _authChannel.name,
      _authChannel.codec.encodeMethodCall(
        const MethodCall('callbackAvailable'),
      ),
      null,
    );
  }

  void mockBrowser(WidgetTester tester) {
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_authChannel, (call) async {
      if (call.method == 'takePendingCallback') {
        callbackReads++;
        final pending = callback;
        callback = null;
        return pending;
      }
      expect(call.method, anyOf('openAuthorizeUrl', 'openLogoutUrl'));
      browser.add(Uri.parse(call.arguments as String));
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(_authChannel, null));
  }
}

class _InboxWrite extends _Request {
  _InboxWrite(this.traffic, this.origin)
      : super(_Response.json({
          'isSuccess': true,
          'responseData': {
            'voAffectedRows': 1,
            'voSummary': _inboxSummary(true),
          },
        }));

  final _ServerTraffic traffic;
  final String origin;
  final body = StringBuffer();

  @override
  void write(Object? object) => body.write(object);

  @override
  Future<HttpClientResponse> close() async {
    await traffic.markRead?.future;
    traffic.readInboxes.add(origin);
    return super.close();
  }
}

class _RuntimeClient extends _Client {
  _RuntimeClient(this.traffic) : super(_Response.text('{}', status: 503));
  final _ServerTraffic traffic;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    final identity = traffic.identities[url.origin];
    final target = identity == _serverA ? _targetA : _targetB;
    final read = traffic.readInboxes.contains(url.origin);
    final result = switch (url.path) {
      '/connect/radish-instance' when identity != null =>
        _Request(_Response.json({
          ...traffic.document,
          'voInstanceId': identity.instanceId,
          'voIssuer': identity.issuer,
        })),
      _inboxPath when identity != null && !traffic.showNotifications =>
        _Request(_Response.json(_emptyInboxResponse())),
      _inboxPath when identity != null => _Request(_Response.json({
          'isSuccess': true,
          'responseData': {
            'voSummary': _inboxSummary(read),
            'voItems': [
              {
                'voGroupId': _inboxGroupId,
                'voLatestNotificationId': '2042219067430928387',
                'voTitle': identity == _serverA ? '站点 A 的留言' : '站点 B 的留言',
                'voContent': '有人评论了你的帖子',
                'voCategory': 'Discussion',
                'voKind': 'PostCommented',
                'voOccurrenceCount': '1',
                'voUnreadOccurrenceCount': read ? '0' : '1',
                'voIsRead': read,
                'voLastOccurredAtUtc': '2026-12-17T08:30:00Z',
                'voTarget': {
                  'voKind': 'ForumPost',
                  'voPostPublicId': target.publicId,
                  'voPostId': _inboxPostId,
                  'voCommentId': target.commentId,
                },
              }
            ],
          },
        })),
      _
          when traffic.showNotifications &&
              identity != null &&
              url.path == '/api/v1/Post/GetById/${target.publicId}' =>
        _Request(_Response.json({
          'isSuccess': true,
          'responseData': {
            'voId': _inboxPostId,
            'voPublicId': target.publicId,
            'voTitle': identity == _serverA ? '站点 A 的帖子' : '站点 B 的帖子',
            'voCategoryId': '17',
            'voAuthorId': '42',
          },
        })),
      '/api/v1/Comment/GetNavigation'
          when traffic.showNotifications && identity != null =>
        _Request(_Response.json({
          'isSuccess': true,
          'responseData': {
            'voCommentId': target.commentId,
            'voPostId': _inboxPostId,
            'voRootCommentId': target.commentId,
            'voIsRootComment': true,
            'voRootPageIndex': 1,
          },
        })),
      '/api/v1/Comment/GetRootComments'
          when traffic.showNotifications && identity != null =>
        _Request(_Response.json({
          'isSuccess': true,
          'responseData': {
            'voItems': [
              {
                'voId': target.commentId,
                'voPostId': _inboxPostId,
                'voContent': identity == _serverA ? '站点 A 的评论' : '站点 B 的评论',
                'voAuthorId': '43',
              },
            ],
          },
        })),
      '/api/v1/PostQuickReply/GetRecentByPostId'
          when traffic.showNotifications && identity != null =>
        _Request(_Response.json({
          'isSuccess': true,
          'responseData': {'voItems': [], 'voTotal': 0},
        })),
      '/api/v1/Post/GetList' when identity != null => _Request(_Response.json({
          'isSuccess': true,
          'data': {
            'data': [
              {
                'voId': _inboxPostId,
                'voTitle': identity == _serverA ? '站点 A 的置顶帖' : '站点 B 的置顶帖',
                'voCategoryId': '17',
                'voAuthorId': '42',
              }
            ],
          },
        })),
      _ => request,
    };
    traffic.requests.add((url, result));
    final error = traffic.discoveryError;
    if (url.path == '/connect/radish-instance' && error != null) {
      throw error;
    }
    return result;
  }

  @override
  Future<HttpClientRequest> putUrl(Uri url) async {
    final result =
        url.path == _markInboxPath ? _InboxWrite(traffic, url.origin) : request;
    traffic.requests.add((url, result));
    return result;
  }

  @override
  Future<HttpClientRequest> postUrl(Uri url) async {
    final result = switch (url.path) {
      '/connect/token' when traffic.tokenResponse != null =>
        _Request(traffic.tokenResponse!),
      '/connect/token' when traffic.accessToken != null =>
        _Request(_Response.json({
          'access_token': traffic.accessToken,
          'refresh_token': 'refresh-${url.host}',
        })),
      _ => request,
    };
    traffic.requests.add((url, result));
    return result;
  }
}

class _LockedKeychain extends InMemorySecureValueStore {
  @override
  Future<void> delete(String key) async {}
}

class _WaitingKeychain extends InMemorySecureValueStore {
  final release = Completer<void>();
  int sessionReads = 0;

  @override
  Future<String?> read(String key) async {
    if (key == SecureSessionStore.boundStorageKey) {
      sessionReads++;
      await release.future;
    }
    return super.read(key);
  }
}

void registerRuntimeServerCases(Map<String, dynamic> document) {
  group('runtime server', () {
    const key = ActiveServerStore.storageKey;
    const savedKey = ServerSelectionController.storageKey;
    const sessionKey = SecureSessionStore.boundStorageKey;
    const attemptKey = SecureAuthorizationAttemptStore.boundStorageKey;
    late _ServerTraffic traffic;
    late _FailingPreferences preferences;
    late InMemorySecureValueStore secure;
    late ActiveServerStore store;

    setUp(() {
      traffic = _ServerTraffic(document);
      preferences = _FailingPreferences();
      secure = InMemorySecureValueStore();
      store = ActiveServerStore(_development.environment, preferences);
    });

    test(
        'a candidate cannot change startup and a bad active record fails closed',
        () async {
      await preferences.write(savedKey, jsonEncode(_serverB.toJson()));
      final initial = await traffic.run(store.restore);
      expect(initial.expected, isNull);
      expect(initial.environment.gatewayBaseUrl, _serverA.origin);
      for (final bad in [
        '{',
        '{}',
        jsonEncode({
          ..._serverB.toJson(),
          'issuer': _serverA.issuer,
        }),
        jsonEncode({
          ..._serverB.toJson(),
          'origin': 'http://localhost',
          'issuer': 'http://localhost/',
        })
      ]) {
        await preferences.write(key, bad);
        await expectLater(traffic.run(store.restore),
            throwsA(ServerSwitchFailure.invalidRecord));
        expect(await preferences.read(key), bad);
      }
      preferences.wrongType = true;
      await expectLater(traffic.run(store.restore),
          throwsA(ServerSwitchFailure.invalidRecord));
      preferences.wrongType = false;
      preferences.failRead = true;
      await expectLater(
          traffic.run(store.restore), throwsA(ServerSwitchFailure.unreadable));
      expect(traffic.requests, isEmpty);
    });

    test(
        'confirmation rechecks identity before touching auth or changing the target',
        () async {
      await preferences.write(key, jsonEncode(_serverA.toJson()));
      await traffic.run(store.restore);
      var clears = 0;
      Future<NativeInstanceDiscovery> activate({bool failClear = false}) =>
          traffic
              .run(() => store.activate(_serverB, clearPendingAuth: () async {
                    clears++;
                    if (failClear) throw Exception('keychain');
                  }));
      traffic.identities[_serverB.origin] = (
        origin: _serverB.origin,
        issuer: _serverB.issuer,
        instanceId: _serverA.instanceId,
      );
      await expectLater(
          activate(), throwsA(ServerSwitchFailure.identityChanged));
      expect(clears, 0);
      traffic.identities[_serverB.origin] = _serverB;
      await expectLater(
          activate(failClear: true), throwsA(ServerSwitchFailure.credentials));
      preferences.failWrite = true;
      await expectLater(activate(), throwsA(ServerSwitchFailure.saveFailed));
      expect(jsonDecode((await preferences.read(key))!), _serverA.toJson());
      expect(store.previous, _serverA);
      preferences.failWrite = false;
      final result = await activate();
      expect(jsonDecode((await preferences.read(key))!), _serverB.toJson());
      expect(result.expected, _serverB);
      expect(result.environment.allowLocalDevelopmentCertificates, isFalse);
      expect(result.environment.authBaseUrl, _serverB.origin);
      expect(result.environment.apiBaseUrl, _serverB.origin);
      expect(result.environment.gatewayBaseUrl, _serverB.origin);
      expect(await traffic.run(result.verifyCurrent), _serverB);
      traffic.identities[_serverB.origin] = (
        origin: _serverB.origin,
        issuer: _serverB.issuer,
        instanceId: _serverA.instanceId,
      );
      await expectLater(traffic.run(result.verifyCurrent),
          throwsA(InstanceDiscoveryFailure.issuerMismatch));
      await expectLater(traffic.run(store.restore),
          throwsA(ServerSwitchFailure.identityChanged));
      for (final (_, request) in traffic.requests) {
        expect(request.headers.values, isNot(contains('authorization')));
        expect(request.followRedirects, isFalse);
      }
    });

    test(
        'write including 401 refresh blocks switching, failure unlocks the old client',
        () async {
      final scope = InstanceRequestScope();
      final first = _Client(_Response.text('{}', status: 401));
      final retry = _Client(_Response.text('{"isSuccess":true,"data":"done"}'));
      final refreshing = Completer<void>();
      final token = Completer<String>();
      final client = HttpRadishApiClient(
        environment: _development.environment,
        requestScope: scope,
        sessionEpoch: () => 1,
        bearerTokenResolver: (
            {rejectedAccessToken, required forceRefresh}) async {
          if (!forceRefresh) return 'token';
          refreshing.complete();
          return token.future;
        },
      );
      final uri = Uri.parse('${_serverA.origin}/api/post');
      final sent = <_Client>[first, retry];
      final write = HttpOverrides.runZoned(
        () => client.post(
            uri: uri, bearerToken: 'token', body: {}, decode: (value) => value),
        createHttpClient: (_) => sent.removeAt(0),
      );
      expect(scope.beginSwitch(), isFalse);
      await refreshing.future;
      expect(scope.beginSwitch(), isFalse);
      token.complete('fresh');
      expect(await write, 'done');
      expect(first.requests, [uri]);
      expect(retry.requests, [uri]);
      expect(scope.beginSwitch(), isTrue);
      await expectLater(client.get(uri: uri, decode: (value) => value),
          throwsA(isA<RadishApiClientException>()));
      scope.cancelSwitch();
      await expectLater(
          traffic.run(() => client.get(uri: uri, decode: (value) => value)),
          throwsA(isA<RadishApiClientException>()));
      expect(traffic.business, [uri]);
      await expectLater(
          traffic.run(() => client.get(
              uri: Uri.parse(_serverB.origin), decode: (value) => value)),
          throwsA(isA<RadishApiClientException>()));
      expect(traffic.requests, hasLength(1));
    });

    for (final authorized in [true, false]) {
      test(
          'retirement stops reads and discards a late response, bearer=$authorized',
          () async {
        final scope = InstanceRequestScope();
        final client = HttpRadishApiClient(
          environment: _development.environment,
          requestScope: scope,
          sessionEpoch: () => 0,
          bearerTokenResolver: (
              {rejectedAccessToken, required forceRefresh}) async {
            expect(forceRefresh, isFalse);
            return 'token';
          },
        );
        final body = StreamController<List<int>>();
        final http =
            _Client(_Response(body.stream, statusCode: authorized ? 401 : 200));
        final sent = Completer<void>();
        body.onListen = sent.complete;
        Future<Object?> send() => HttpOverrides.runZoned(
              () => client.get(
                uri: Uri.parse('${_serverA.origin}/api/items'),
                bearerToken: authorized ? 'token' : null,
                decode: (_) => fail('retired body must not reach a repository'),
              ),
              createHttpClient: (_) => http,
            );
        final result = send();
        await sent.future;
        expect(http.request.followRedirects, isFalse);
        expect(scope.beginSwitch(), isTrue);
        scope.retire();
        expect(http.forceClosed, isTrue);
        final check =
            expectLater(result, throwsA(isA<RadishApiClientException>()));
        body.add(utf8.encode('{"isSuccess":true,"data":"late"}'));
        await body.close();
        await check;
        await expectLater(send(), throwsA(isA<RadishApiClientException>()));
        expect(http.requests, hasLength(1));
      });
    }

    RadishApp app(WidgetTester tester) =>
        tester.widget<RadishApp>(find.byType(RadishApp));

    Future<void> launch(WidgetTester tester,
        {Size size = const Size(1200, 960), bool settle = true}) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      traffic.mockBrowser(tester);
      await tester.pumpWidget(NativeServerHost(
        platform: RadishPlatformKind.macos,
        key: UniqueKey(),
        buildEnvironment: _development.environment,
        preferences: preferences,
        secureValues: secure,
        themePreferences: InMemoryRadishThemePreferenceStore(),
      ));
      if (settle) {
        await tester.pumpAndSettle();
      } else {
        await tester.pump();
      }
    }

    Future<void> tap(WidgetTester tester, Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> openMenu(WidgetTester tester) =>
        tap(tester, find.byKey(const Key('radish-account-action')));

    Future<void> chooseSaved(WidgetTester tester) async {
      await openMenu(tester);
      await tap(tester, find.text('服务器选择'));
      await tap(tester, find.text('切换到已保存的服务器'));
    }

    testWidgets(
        'same post ID renders only content from the active site and ignores an old selector',
        (tester) => traffic.run(() async {
              await preferences.write(savedKey, jsonEncode(_serverB.toJson()));
              await launch(tester);
              final staleSwitch =
                  app(tester).serverSelector!.controller.onActivate!;
              await tap(tester, find.text('论坛'));
              expect(find.text('站点 A 的置顶帖'), findsOneWidget);
              expect(find.text('站点 B 的置顶帖'), findsNothing);
              await chooseSaved(tester);
              await tap(tester, find.text('确认切换'));
              await tap(tester, find.text('论坛'));
              expect(find.text('站点 A 的置顶帖'), findsNothing);
              expect(find.text('站点 B 的置顶帖'), findsOneWidget);
              await expectLater(
                  staleSwitch(_serverA), throwsA(ServerSwitchFailure.stale));
              expect(jsonDecode((await preferences.read(key))!),
                  _serverB.toJson());
            }));

    testWidgets(
        'a cold signal stays pending until restore and the host detaches on disposal',
        (tester) => traffic.run(() async {
              final locked = _WaitingKeychain();
              secure = locked;
              await secure.write(
                  attemptKey,
                  jsonEncode(NativeOidcAuthorizationAttempt(
                    state: 'cold-state',
                    codeVerifier: 'v' * 43,
                    redirectUri: _development.environment.nativeOidcRedirectUri,
                    startedAt: DateTime.now().toUtc(),
                    instance: _serverA,
                  ).toJson()));
              await launch(tester, settle: false);
              expect(app(tester).sessionController.state.isRestoring, isTrue);
              traffic.callback = jsonEncode({
                'type': 'login',
                'state': 'cold-state',
                'iss': _serverA.issuer,
                'error': 'access_denied',
              });
              await traffic.signalCallback(tester);
              await tester.pump();
              expect(traffic.callbackReads, 0);
              expect(await secure.read(attemptKey), isNotNull);
              locked.release.complete();
              await tester.pumpAndSettle();
              expect(traffic.callbackReads, 1);
              expect(await secure.read(attemptKey), isNull);
              expect(app(tester).authController.state.lastErrorMessage,
                  contains('取消登录'));
              expect(
                  traffic.requests
                      .any((entry) => entry.$1.path == '/connect/token'),
                  isFalse);
              await tester.pumpWidget(const SizedBox.shrink());
              await traffic.signalCallback(tester);
              await tester.pump();
              expect(traffic.callbackReads, 1);
            }));

    testWidgets(
        'same account ID signs in and out at each origin using fresh credentials',
        (tester) => traffic.run(() async {
              await preferences.write(savedKey, jsonEncode(_serverB.toJson()));
              await launch(tester);
              for (final server in [_serverA, _serverB]) {
                traffic.requests.clear();
                final current = app(tester);
                await openMenu(tester);
                await tap(tester, find.text('登录').last);
                await tap(tester, find.text('在当前服务器登录'));
                final authorize = traffic.browser.last;
                expect(authorize.origin, server.origin);
                final claims = base64Url.encode(utf8.encode(jsonEncode({
                  'sub': '42',
                  'exp': DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600,
                })));
                final token = 'test.$claims.${server.instanceId}';
                traffic.accessToken = token;
                traffic.callback = jsonEncode({
                  'type': 'login',
                  'code': 'abc',
                  'iss': server.issuer,
                  'state': authorize.queryParameters['state'],
                });
                // 窗口已在前台。两站都必须仅凭原生信号完成一次换码。
                await traffic.signalCallback(tester);
                await tester.pumpAndSettle();
                expect(traffic.callback, isNull);
                await traffic.signalCallback(tester);
                await current.authController.consumePendingCallback();
                await tester.pumpAndSettle();
                final session = current.sessionController.state.session!;
                expect(session.userId, '42');
                expect(session.instance, server);
                expect(session.accessToken, token);
                expect(
                    traffic.requests
                        .where((entry) => entry.$1.path == '/connect/token')
                        .single
                        .$1
                        .origin,
                    server.origin);
                final privateRequests = traffic.requests.where((entry) =>
                    entry.$2.headers.values.containsKey('authorization'));
                expect(privateRequests, isNotEmpty);
                for (final (uri, request) in privateRequests) {
                  expect(uri.origin, server.origin);
                  expect(request.headers.values['authorization'],
                      ['Bearer $token']);
                }
                await openMenu(tester);
                await tap(tester, find.text('退出登录'));
                expect(traffic.browser.last.origin, server.origin);
                expect(current.sessionController.state.isAnonymous, isTrue);
                expect(await secure.read(sessionKey), isNull);
                if (server == _serverA) {
                  await chooseSaved(tester);
                  await tap(tester, find.text('确认切换'));
                }
              }
            }));

    testWidgets(
        'same-origin replacement cannot log in until ID is reviewed and confirmed again',
        (tester) => traffic.run(() async {
              await preferences.write(key, jsonEncode(_serverB.toJson()));
              await preferences.write(savedKey, jsonEncode(_serverB.toJson()));
              await launch(tester);
              final replacement = (
                origin: _serverB.origin,
                issuer: _serverB.issuer,
                instanceId: _serverA.instanceId
              );
              traffic.identities[_serverB.origin] = replacement;
              await openMenu(tester);
              await tap(tester, find.text('登录').last);
              await tap(tester, find.text('在当前服务器登录'));
              expect(traffic.browser, isEmpty);
              expect(await secure.read(attemptKey), isNull);
              await launch(tester);
              expect(find.text('未能恢复服务器'), findsOneWidget);
              await tap(tester, find.text('重新选择服务器'));
              expect(find.textContaining('实例 ID 已改变'), findsOneWidget);
              await tap(tester, find.text('确认替换'));
              expect(jsonDecode((await preferences.read(key))!),
                  _serverB.toJson());
              await tap(tester, find.text('切换到已保存的服务器'));
              expect(find.textContaining('请核对后再继续'), findsOneWidget);
              await tap(tester, find.text('确认切换'));
              expect(
                  app(tester).serverSelector!.controller.active, replacement);
              expect(traffic.browser, isEmpty);
            }));

    for (final outcome in ['wait', 'skip', 'denied']) {
      testWidgets(
          'slow keychain read has a safe guest exit ($outcome)',
          (tester) => traffic.run(() async {
                final locked = _WaitingKeychain();
                secure = locked;
                final record = jsonEncode(AuthSession(
                  instance: _serverA,
                  accessToken: 'initial-access',
                  refreshToken: 'initial-refresh',
                  userId: '42',
                  expiresAt:
                      DateTime.now().toUtc().add(const Duration(hours: 1)),
                ).toJson());
                await locked.write(sessionKey, record);
                await launch(tester,
                    size: outcome == 'skip'
                        ? const Size(380, 342)
                        : const Size(1200, 910),
                    settle: false);
                final current = app(tester);
                final sessions = current.sessionController;
                final auth = current.authController;
                await tester.pump(const Duration(milliseconds: 9999));
                expect(find.text('正在恢复会话'), findsOneWidget);
                expect(find.text('以游客身份进入'), findsNothing);
                await tester.pump(const Duration(milliseconds: 1));
                final macos =
                    Theme.of(tester.element(find.text('继续等待'))).platform ==
                        TargetPlatform.macOS;
                expect(
                    find.text(macos ? '正在等待钥匙串' : '正在等待安全存储'), findsOneWidget);
                expect(find.textContaining('macOS'),
                    macos ? findsOneWidget : findsNothing);
                expect(sessions.state.session, isNull);
                expect(traffic.requests, isEmpty);
                await tester.tap(find.text('继续等待'));
                await tester.pump();
                expect(find.text('正在恢复会话'), findsOneWidget);
                expect(locked.sessionReads, 1);
                if (outcome == 'wait') {
                  locked.release.complete();
                  await tester.pumpAndSettle();
                  expect(sessions.state.session?.userId, '42');
                  expect(sessions.state.waitingForKeychain, isFalse);
                  expect(locked.sessionReads, 1);
                  await tester.pump(const Duration(seconds: 12));
                  expect(find.text('继续等待'), findsNothing);
                  return;
                }
                await tester.pump(const Duration(seconds: 10));
                await tester.tap(find.text('以游客身份进入'));
                await tester.pumpAndSettle();
                expect(find.text('正在以游客身份浏览'), findsOneWidget);
                expect(sessions.state.isAnonymous, isTrue);
                expect(sessions.canStartLogin, isFalse);
                expect(auth.beginServerSwitch(), isFalse);
                await auth.startLogin(onConfirmed: () async => fail('blocked'));
                traffic.callback = jsonEncode({
                  'type': 'login',
                  'state': 'ignored-while-waiting',
                  'iss': _serverA.issuer,
                  'code': 'late',
                });
                await traffic.signalCallback(tester);
                await tester.pump();
                expect(traffic.callback, isNull);
                expect(auth.state.lastErrorMessage, isNull);
                expect(traffic.browser, isEmpty);
                expect(locked.sessionReads, 1);
                if (outcome == 'denied') {
                  locked.release
                      .completeError(PlatformException(code: 'denied'));
                } else {
                  locked.release.complete();
                }
                await tester.pumpAndSettle();
                expect(sessions.canStartLogin, isTrue);
                expect(sessions.canSwitchServer, isTrue);
                expect(sessions.state.session, isNull);
                expect(sessions.state.lastErrorMessage, isNull);
                expect(find.text('正在以游客身份浏览'), findsNothing);
                expect(
                    traffic.requests.any((entry) =>
                        entry.$1.path.startsWith('/connect/') ||
                        entry.$2.headers.values.containsKey('authorization')),
                    isFalse);
                if (outcome == 'skip') {
                  expect(await locked.read(sessionKey), record);
                }
              }),
          variant: const TargetPlatformVariant(
              {TargetPlatform.macOS, TargetPlatform.android}));
    }

    testWidgets(
        'a keychain delete without effect blocks activation',
        (tester) => traffic.run(() async {
              secure = _LockedKeychain();
              await secure.write(attemptKey, 'unreadable old attempt');
              await preferences.write(savedKey, jsonEncode(_serverB.toJson()));
              await launch(tester);
              await chooseSaved(tester);
              await tap(tester, find.text('确认切换'));
              expect(find.textContaining('检查安全存储'), findsOneWidget);
              expect(app(tester).environment.gatewayBaseUrl, _serverA.origin);
              expect(await preferences.read(key), isNull);
              expect(await secure.read(attemptKey), isNotNull);
            }));

    testWidgets(
        'real app switches A to B to A, boots B, pins OIDC and drops stale callbacks',
        (tester) => traffic.run(() async {
              await preferences.write(savedKey, jsonEncode(_serverB.toJson()));
              await secure.write(
                  SecureSessionStore.storageKey, 'legacy-session');
              await secure.write(
                  SecureAuthorizationAttemptStore.storageKey, 'legacy-attempt');
              await launch(tester);
              final original = app(tester);
              expect(original.environment.gatewayBaseUrl, _serverA.origin);
              expect(traffic.business, isNotEmpty);
              expect(traffic.business.map((uri) => uri.origin).toSet(),
                  {_serverA.origin});
              await openMenu(tester);
              await tap(tester, find.text('登录').last);
              expect(find.text('切换到已保存的服务器'), findsNothing);
              await tap(tester, find.text('在当前服务器登录'));
              final pending = traffic.browser.single;
              expect(pending.origin, _serverA.origin);
              await expectLater(
                  original.serverSelector!.controller.onActivate!(_serverB),
                  throwsA(ServerSwitchFailure.busy));
              await original.authController.consumePendingCallback();
              await tester.pumpAndSettle();
              expect(await secure.read(attemptKey), isNotNull);
              await chooseSaved(tester);
              expect(await preferences.read(key), isNull);
              traffic.requests.clear();
              await tap(tester, find.text('确认切换'));
              final other = app(tester);
              expect(other.environment.gatewayBaseUrl, _serverB.origin);
              expect(other.sessionController.state.isAnonymous, isTrue);
              expect(other.instanceFollowUps,
                  isNot(same(original.instanceFollowUps)));
              expect(
                  other.authController, isNot(same(original.authController)));
              expect(
                  other.forumRepository, isNot(same(original.forumRepository)));
              expect(other.notificationRepository,
                  isNot(same(original.notificationRepository)));
              expect(
                  (other.notificationRepository as HttpNotificationRepository)
                      .endpoints
                      .apiBaseUri
                      .origin,
                  _serverB.origin);
              expect(
                  buildRadishPublicUrl(
                      environment: other.environment, publicPath: '/forum/42'),
                  '${_serverB.origin}/forum/42');
              expect(traffic.business, isNotEmpty);
              expect(traffic.business.map((uri) => uri.origin).toSet(),
                  {_serverB.origin});
              expect(await secure.read(attemptKey), isNull);
              expect(await secure.read(SecureSessionStore.storageKey),
                  'legacy-session');
              expect(
                  await secure.read(SecureAuthorizationAttemptStore.storageKey),
                  'legacy-attempt');
              await expectLater(original.forumRepository.getTopCategories(),
                  throwsA(isA<RadishApiClientException>()));
              await original.authController.startLogin();
              expect(traffic.browser, [pending]);
              traffic.requests.clear();
              await launch(tester);
              expect(traffic.requests.first.$1.toString(),
                  '${_serverB.origin}/connect/radish-instance');
              expect(app(tester).environment.authBaseUrl, _serverB.origin);
              await openMenu(tester);
              await tap(tester, find.text('登录').last);
              await tap(tester, find.text('在当前服务器登录'));
              expect(traffic.browser.last.origin, _serverB.origin);
              await app(tester).authController.consumePendingCallback();
              await tester.pumpAndSettle();
              await openMenu(tester);
              await tap(tester, find.text('服务器选择'));
              await tap(tester, find.text('切回构建服务器'));
              traffic.callback = jsonEncode({
                'type': 'login',
                'state': pending.queryParameters['state'],
                'iss': _serverA.issuer,
                'code': 'late'
              });
              await tap(tester, find.text('确认切换'));
              final back = app(tester);
              expect(back.serverSelector!.controller.active, _serverA);
              expect(back.environment.gatewayBaseUrl, _serverA.origin);
              expect(
                  back.forumRepository, isNot(same(original.forumRepository)));
              expect(back.sessionController.state.isAnonymous, isTrue);
              expect(
                  traffic.requests
                      .any((entry) => entry.$1.path == '/connect/token'),
                  isFalse);
              expect(await secure.read(attemptKey), isNull);
              expect(await secure.read(sessionKey), isNull);
              expect(tester.takeException(), isNull);
            }));

    testWidgets(
        'failure and cancellation keep the guest draft, success discards it',
        (tester) => traffic.run(() async {
              await preferences.write(savedKey, jsonEncode(_serverB.toJson()));
              await launch(tester);
              final initial = app(tester);
              await tap(tester, find.text('论坛'));
              await tap(tester, find.byKey(const Key('forum-open-composer')));
              await tester.enterText(
                  find.byType(TextField).first, '仅留在服务器 A 的草稿');
              await tap(tester, find.byKey(const Key('forum-composer-close')));
              await chooseSaved(tester);
              expect(find.text('放弃草稿并切换'), findsOneWidget);
              await tap(tester, find.text('取消'));
              await tap(tester, find.byTooltip('关闭'));
              await tap(tester, find.byKey(const Key('forum-open-composer')));
              expect(find.text('仅留在服务器 A 的草稿'), findsOneWidget);
              await tap(tester, find.byKey(const Key('forum-composer-close')));
              await chooseSaved(tester);
              preferences.failWrite = true;
              await tap(tester, find.text('放弃草稿并切换'));
              expect(find.textContaining('未能保存切换结果'), findsOneWidget);
              expect(app(tester), same(initial));
              await tap(tester, find.text('取消'));
              await tap(tester, find.text('切换到已保存的服务器'));
              preferences.failWrite = false;
              await tap(tester, find.text('放弃草稿并切换'));
              expect(app(tester).environment.gatewayBaseUrl, _serverB.origin);
              await tap(tester, find.text('论坛'));
              await tap(tester, find.byKey(const Key('forum-open-composer')));
              expect(find.text('仅留在服务器 A 的草稿'), findsNothing);
              expect(tester.takeException(), isNull);
            }));

    testWidgets(
        'failed active restore never falls through to build, retry restores only verified owner',
        (tester) => traffic.run(() async {
              await preferences.write(key, jsonEncode(_serverB.toJson()));
              await SecureSessionStore(
                      secureValues: secure, instanceBound: true)
                  .write(AuthSession(
                instance: _serverB,
                userId: '42',
                accessToken: 'token-b',
                refreshToken: 'refresh-b',
                expiresAt: DateTime.now().toUtc().add(const Duration(days: 1)),
              ));
              traffic.identities.remove(_serverB.origin);
              await launch(tester);
              expect(find.text('未能恢复服务器'), findsOneWidget);
              expect(find.byType(RadishApp), findsNothing);
              expect(traffic.requests.single.$1.origin, _serverB.origin);
              expect(await secure.read(sessionKey), isNotNull);
              traffic.identities[_serverB.origin] = _serverB;
              await tap(tester, find.text('重试连接'));
              final current = app(tester);
              expect(current.sessionController.state.isAuthenticated, isTrue);
              expect(
                  current.sessionController.state.session?.instance, _serverB);
              expect(
                  traffic.requests
                      .every((entry) => entry.$1.origin == _serverB.origin),
                  isTrue);
              expect(
                  traffic.requests
                      .where(
                          (entry) => entry.$1.path.contains('/Notification/'))
                      .first
                      .$2
                      .headers
                      .values['authorization'],
                  ['Bearer token-b']);
              await openMenu(tester);
              expect(find.text(_serverB.origin), findsOneWidget);
              expect(find.text('服务器选择'), findsNothing);
              await expectLater(
                  current.serverSelector!.controller.onActivate!(_serverA),
                  throwsA(ServerSwitchFailure.busy));
              expect(await secure.read(sessionKey), isNotNull);
            }));

    testWidgets(
        'compact recovery can explicitly select another verified server',
        (tester) => traffic.run(() async {
              await preferences.write(key, 'damaged');
              await preferences.write(savedKey, jsonEncode(_serverB.toJson()));
              await secure.write(sessionKey, 'suspended');
              await launch(tester, size: const Size(390, 710));
              expect(traffic.requests, isEmpty);
              await tap(tester, find.text('重新选择服务器'));
              await tap(tester, find.text('切换到已保存的服务器'));
              await tap(tester, find.text('确认切换'));
              expect(app(tester).environment.gatewayBaseUrl, _serverB.origin);
              expect(await secure.read(sessionKey), isNull);
              expect(
                  traffic.requests
                      .every((entry) => entry.$1.origin == _serverB.origin),
                  isTrue);
              expect(tester.takeException(), isNull);
            }));
  });
}
