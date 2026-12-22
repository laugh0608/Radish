import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:radish_flutter/core/auth/session_controller.dart';
import 'package:radish_flutter/core/auth/session_refresh_service.dart';
import 'package:radish_flutter/core/auth/session_store.dart';
import 'package:radish_flutter/core/config/app_environment.dart';
import 'package:radish_flutter/core/network/radish_api_endpoints.dart';
import 'package:radish_flutter/core/network/radish_api_client.dart';
import 'package:radish_flutter/features/notifications/data/notification_repository.dart';
import 'package:radish_flutter/features/notifications/notification_inbox_controller.dart';

void main() {
  test('http api client decodes backend MessageModel envelope', () async {
    await _withHttpServer(
      handler: (request) async {
        request.response.headers.contentType = ContentType.json;
        request.response.write(
          jsonEncode({
            'isSuccess': true,
            'statusCode': 200,
            'messageInfo': '查询成功',
            'responseData': {
              'voCanBuy': true,
              'voReason': null,
            },
          }),
        );
        await request.response.close();
      },
      run: (uri) async {
        final client = HttpRadishApiClient(
          environment: _localHttpEnvironment(uri),
        );

        final result = await client.get<Map<String, Object?>>(
          uri: uri,
          decode: (json) => Map<String, Object?>.from(json as Map),
        );

        expect(result['voCanBuy'], isTrue);
        expect(result['voReason'], isNull);
      },
    );
  });

  test('http api client reports empty unauthorized response as login issue',
      () async {
    await _withHttpServer(
      handler: (request) async {
        request.response.statusCode = HttpStatus.unauthorized;
        await request.response.close();
      },
      run: (uri) async {
        final client = HttpRadishApiClient(
          environment: _localHttpEnvironment(uri),
        );

        await expectLater(
          client.get<void>(
            uri: uri,
            decode: (_) {},
          ),
          throwsA(
            isA<RadishApiClientException>()
                .having((error) => error.statusCode, 'statusCode', 401)
                .having(
                  (error) => error.message,
                  'message',
                  contains('登录已失效，请重新登录'),
                ),
          ),
        );
      },
    );
  });

  test('http api client keeps successful non-envelope response invalid',
      () async {
    await _withHttpServer(
      handler: (request) async {
        request.response.headers.contentType = ContentType.json;
        request.response.write(jsonEncode({'voCanBuy': true}));
        await request.response.close();
      },
      run: (uri) async {
        final client = HttpRadishApiClient(
          environment: _localHttpEnvironment(uri),
        );

        await expectLater(
          client.get<void>(
            uri: uri,
            decode: (_) {},
          ),
          throwsA(
            isA<RadishApiClientException>().having(
              (error) => error.message,
              'message',
              contains('接口返回格式异常'),
            ),
          ),
        );
      },
    );
  });

  test('http api client refreshes and retries an authenticated 401 once',
      () async {
    var requestCount = 0;
    final forceRefreshCalls = <bool>[];

    await _withHttpServer(
      handler: (request) async {
        requestCount += 1;
        final authorization =
            request.headers.value(HttpHeaders.authorizationHeader);
        if (authorization == 'Bearer access-old') {
          request.response.statusCode = HttpStatus.unauthorized;
          await request.response.close();
          return;
        }

        expect(authorization, 'Bearer access-new');
        request.response.headers.contentType = ContentType.json;
        request.response.write(
          jsonEncode({
            'isSuccess': true,
            'statusCode': 200,
            'messageInfo': '查询成功',
            'responseData': {'voCanBuy': true},
          }),
        );
        await request.response.close();
      },
      run: (uri) async {
        final client = HttpRadishApiClient(
          environment: _localHttpEnvironment(uri),
          bearerTokenResolver: ({
            rejectedAccessToken,
            required forceRefresh,
          }) async {
            forceRefreshCalls.add(forceRefresh);
            return forceRefresh ? 'access-new' : rejectedAccessToken;
          },
        );

        final result = await client.get<Map<String, Object?>>(
          uri: uri,
          bearerToken: 'access-old',
          decode: (json) => Map<String, Object?>.from(json as Map),
        );

        expect(result['voCanBuy'], isTrue);
      },
    );

    expect(requestCount, 2);
    expect(forceRefreshCalls, [false, true]);
  });

  for (final switchedLogin in [true, false]) {
    test(
        switchedLogin
            ? 'a single-site inbox PUT cannot follow a 401 into another login'
            : 'a refresh changing the subject within an epoch retires the inbox and prevents replay',
        () async {
      final tokens = <String?>[];
      late SessionController session;
      AuthSession account(String user) => AuthSession(
            accessToken: 'access-$user',
            refreshToken: 'refresh-$user',
            userId: user,
            expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
          );
      await _withHttpServer(
        handler: (request) async {
          if (request.uri.path == '/connect/token') {
            expect(switchedLogin, isFalse);
            final payload = base64Url.encode(utf8.encode(jsonEncode({
              'sub': 'b',
              'exp': account('b').expiresAt.millisecondsSinceEpoch ~/ 1000,
            })));
            request.response
                .write(jsonEncode({'access_token': 'test.$payload.token'}));
            await request.response.close();
            return;
          }
          expect(request.method, 'PUT');
          expect(
              request.uri.path, '/api/v1/Notification/MarkInboxGroupsAsRead');
          tokens.add(request.headers.value(HttpHeaders.authorizationHeader));
          expect(jsonDecode(await utf8.decoder.bind(request).join()), {
            'groupIds': ['123']
          });
          if (switchedLogin) await session.setSession(account('b'));
          request.response.statusCode = HttpStatus.unauthorized;
          await request.response.close();
        },
        run: (uri) async {
          final environment = _localHttpEnvironment(uri);
          session = SessionController(
              sessionStore: InMemorySessionStore(),
              refreshService: SessionRefreshService(environment: environment));
          addTearDown(session.dispose);
          await session.setSession(account('a'));
          final repository = HttpNotificationRepository(
            apiClient: HttpRadishApiClient.singleInstanceSession(
              environment: environment,
              sessionEpoch: () => session.sessionEpoch,
              userId: () => session.state.session?.userId,
              bearerTokenResolver: session.resolveAccessToken,
            ),
            endpoints: RadishApiEndpoints(environment),
          );
          final epoch = session.sessionEpoch;
          final inbox = NotificationInboxController(session, repository);
          addTearDown(inbox.dispose);
          expect(inbox.isCurrent, isTrue);
          await expectLater(
            repository.markGroupAsRead(accessToken: 'access-a', groupId: '123'),
            throwsA(isA<RadishApiClientException>()
                .having((e) => e.message, 'message', contains('会话已变更'))),
          );
          expect(session.state.session?.userId, 'b');
          expect(session.sessionEpoch == epoch, !switchedLogin);
          expect(inbox.isCurrent, isFalse);
          expect(tokens, ['Bearer access-a']);
        },
      );
    });
  }

  test('a 401 still refreshes once when the notification owner is unchanged',
      () async {
    final tokens = <String?>[];
    await _withHttpServer(
      handler: (request) async {
        tokens.add(request.headers.value(HttpHeaders.authorizationHeader));
        if (tokens.length == 1) {
          request.response.statusCode = HttpStatus.unauthorized;
        } else {
          request.response.write(jsonEncode({
            'isSuccess': true,
            'responseData': {
              'voAffectedRows': 2,
              'voSummary': {
                'voRevision': '2',
                'voUnreadGroupCount': '0',
                'voUnreadOccurrenceCount': '0'
              },
            }
          }));
        }
        await request.response.close();
      },
      run: (uri) async {
        final environment = _localHttpEnvironment(uri);
        final repository = HttpNotificationRepository(
          apiClient: HttpRadishApiClient.singleInstanceSession(
            environment: environment,
            sessionEpoch: () => 7,
            userId: () => 'a',
            bearerTokenResolver: (
                    {rejectedAccessToken, required forceRefresh}) async =>
                forceRefresh ? 'fresh' : rejectedAccessToken,
          ),
          endpoints: RadishApiEndpoints(environment),
        );
        final receipt = await repository.markGroupAsRead(
            accessToken: 'old', groupId: '123');
        expect(receipt.affectedRows, 2);
        expect(tokens, ['Bearer old', 'Bearer fresh']);
      },
    );
  });
}

Future<void> _withHttpServer({
  required Future<void> Function(HttpRequest request) handler,
  required Future<void> Function(Uri uri) run,
}) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  server.listen((request) async {
    await handler(request);
  });

  try {
    await run(
      Uri.parse(
        'http://${InternetAddress.loopbackIPv4.address}:${server.port}/api/v1/Shop/CheckCanBuy/100061',
      ),
    );
  } finally {
    await server.close(force: true);
  }
}

AppEnvironment _localHttpEnvironment(Uri uri) {
  final baseUrl = '${uri.scheme}://${uri.host}:${uri.port}';

  return AppEnvironment(
    name: 'test',
    apiBaseUrl: baseUrl,
    authBaseUrl: baseUrl,
    gatewayBaseUrl: baseUrl,
    oidcClientId: 'radish-client',
    nativeOidcRedirectUri: 'radish://oidc/callback',
    nativeOidcPostLogoutRedirectUri: 'radish://oidc/logout-complete',
    oidcScopes: 'openid profile offline_access radish-api',
  );
}
