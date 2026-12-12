import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radish_flutter/app/platform_services.dart';
import 'package:radish_flutter/core/auth/authorization_code_exchange_service.dart';
import 'package:radish_flutter/core/auth/native_auth_controller.dart';
import 'package:radish_flutter/core/auth/native_auth_gateway.dart';
import 'package:radish_flutter/core/auth/session_controller.dart';
import 'package:radish_flutter/core/auth/session_refresh_service.dart';
import 'package:radish_flutter/core/auth/session_store.dart';
import 'package:radish_flutter/core/config/app_environment.dart';
import 'package:radish_flutter/core/network/native_instance_discovery.dart';
import 'package:radish_flutter/core/storage/secure_value_store.dart';
import 'package:radish_flutter/core/storage/string_preference_store.dart';

const _environment = AppEnvironment.development();
const _original = (
  origin: 'https://localhost:5000',
  instanceId: '7546a094-41fe-4df1-8503-9aaa76735574',
  issuer: 'https://localhost:5000/',
);
const _replaced = (
  origin: 'https://localhost:5000',
  instanceId: '6fbf6a85-dd50-40c7-8ecd-4257c95ca6b3',
  issuer: 'https://localhost:5000/',
);
const _moved = (
  origin: 'https://other.radishx.com',
  instanceId: '7546a094-41fe-4df1-8503-9aaa76735574',
  issuer: 'https://other.radishx.com/',
);

AuthSession _session({ServerIdentity? instance, String token = 'access'}) =>
    AuthSession(
      instance: instance,
      accessToken: token,
      refreshToken: 'refresh',
      userId: 'user-42',
      expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
    );

class _Exchange implements AuthorizationCodeExchangeService {
  int calls = 0;
  Completer<AuthSession>? pending;
  final started = Completer<void>();

  @override
  Future<AuthSession> redeemAuthorizationCode({
    required String code,
    required String redirectUri,
    required String codeVerifier,
  }) async {
    calls++;
    if (!started.isCompleted) started.complete();
    return pending == null ? _session() : await pending!.future;
  }
}

class _Refresh extends SessionRefreshService {
  _Refresh() : super(environment: _environment);
  int calls = 0;
  Completer<AuthSession>? pending;
  final started = Completer<void>();

  @override
  Future<AuthSession> refresh(AuthSession session) async {
    calls++;
    if (!started.isCompleted) started.complete();
    return pending == null ? _session(token: 'rotated') : await pending!.future;
  }
}

class _BlockedStore extends InMemorySessionStore {
  _BlockedStore() : super(initialSession: _session(instance: _original));
  final writing = Completer<void>();
  final release = Completer<void>();

  @override
  Future<void> write(AuthSession session) async {
    writing.complete();
    await release.future;
    await super.write(session);
  }
}

void main() {
  late InMemoryNativeAuthGateway gateway;
  late _Exchange exchange;
  late _Refresh refresh;
  late InMemorySessionStore store;
  late SessionController sessions;
  late NativeAuthController auth;
  late ServerIdentity actual;
  InstanceDiscoveryFailure? failure;
  var checks = 0;

  Future<ServerIdentity> verify() async {
    checks++;
    if (failure != null) throw failure!;
    return actual;
  }

  SessionController controller(SessionStore store) => SessionController(
        sessionStore: store,
        refreshService: refresh,
        verifyInstance: verify,
      );

  NativeAuthController createAuth() => NativeAuthController(
        environment: _environment,
        sessionController: sessions,
        gateway: gateway,
        exchangeService: exchange,
        confirmLogin: () async => true,
      );

  Future<void> callback({
    String? state,
    String? issuer = 'https://localhost:5000/',
    String? code = 'code',
    String? error,
  }) async {
    gateway.setPendingCallback(NativeAuthCallbackPayload(
      type: NativeAuthCallbackType.login,
      state: state ?? gateway.lastAuthorizeUri!.queryParameters['state'],
      issuer: issuer,
      code: code,
      error: error,
    ));
    await auth.consumePendingCallback();
  }

  setUp(() async {
    checks = 0;
    actual = _original;
    failure = null;
    gateway = InMemoryNativeAuthGateway();
    exchange = _Exchange();
    refresh = _Refresh();
    store = InMemorySessionStore();
    sessions = controller(store);
    await sessions.restore();
    auth = createAuth();
  });

  test('macOS uses separate keys and never adopts or removes v1 credentials',
      () async {
    final values = InMemorySecureValueStore();
    final legacy = RadishPlatformServices.forPlatform(RadishPlatformKind.ios,
        secureValues: values, preferences: InMemoryStringPreferenceStore());
    final mac = RadishPlatformServices.forPlatform(RadishPlatformKind.macos,
        secureValues: values, preferences: InMemoryStringPreferenceStore());
    await legacy.sessionStore.write(_session());
    await auth.startLogin();
    final attempt = (await gateway.readAuthorizationAttempt())!;
    await legacy.authGateway
        .writeAuthorizationAttempt(NativeOidcAuthorizationAttempt(
      state: 'old',
      codeVerifier: attempt.codeVerifier,
      redirectUri: attempt.redirectUri,
      startedAt: attempt.startedAt,
    ));
    final oldSession = await values.read(SecureSessionStore.storageKey);
    final oldAttempt =
        await values.read(SecureAuthorizationAttemptStore.storageKey);
    final restored = controller(mac.sessionStore);
    await restored.restore();
    expect(restored.state.isAnonymous, isTrue);
    expect(await mac.authGateway.readAuthorizationAttempt(), isNull);
    expect(checks, 1);
    await mac.authGateway.writeAuthorizationAttempt(attempt);
    final bound = (await mac.authGateway.readAuthorizationAttempt())!;
    expect(bound.instance, _original);
    expect(bound.state, attempt.state);
    await mac.sessionStore.write(_session(instance: _original));
    expect((await mac.sessionStore.read())?.instance, _original);
    await mac.authGateway.clearAuthorizationAttempt();
    await mac.sessionStore.clear();
    expect(await mac.sessionStore.read(), isNull);
    expect(await mac.authGateway.readAuthorizationAttempt(), isNull);
    expect(await values.read(SecureSessionStore.storageKey), oldSession);
    expect(await values.read(SecureAuthorizationAttemptStore.storageKey),
        oldAttempt);
  });

  testWidgets(
      'macOS channel cold start checks iss before consuming the v2 record',
      (tester) async {
    const channel = MethodChannel('radish.flutter/native_auth');
    final messenger = tester.binding.defaultBinaryMessenger;
    final values = InMemorySecureValueStore();
    final mac = RadishPlatformServices.forPlatform(RadishPlatformKind.macos,
        secureValues: values, preferences: InMemoryStringPreferenceStore());
    const context = {
      'tabIndex': 1,
      'forumTarget': {'postId': 'private-route'}
    };
    await auth.startLogin(returnContext: context);
    expect(
        gateway.lastAuthorizeUri.toString(), isNot(contains('private-route')));
    final attempt = (await gateway.readAuthorizationAttempt())!;
    await mac.authGateway.writeAuthorizationAttempt(attempt);
    sessions = controller(mac.sessionStore);
    await sessions.restore();
    final coldAuth = NativeAuthController(
      environment: _environment,
      sessionController: sessions,
      gateway: mac.authGateway,
      exchangeService: exchange,
    );
    var issuer = _moved.issuer;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'takePendingCallback');
      return jsonEncode({
        'type': 'login',
        'code': 'code',
        'state': attempt.state,
        'iss': issuer,
      });
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await coldAuth.consumePendingCallback();
    expect(exchange.calls, 0);
    expect(sessions.takeLoginReturn(), isNull);
    expect((await mac.authGateway.readAuthorizationAttempt())?.state,
        attempt.state);
    issuer = _original.issuer;
    await coldAuth.consumePendingCallback();
    expect(exchange.calls, 1);
    expect(sessions.takeLoginReturn(), context);
    expect(sessions.takeLoginReturn(), isNull);
    expect(await values.read(SecureSessionStore.boundStorageKey),
        isNot(contains('private-route')));
    expect(await mac.authGateway.readAuthorizationAttempt(), isNull);
    final restored = controller(mac.sessionStore);
    await restored.restore();
    expect(restored.takeLoginReturn(), isNull);
    expect(restored.state.session?.instance, _original);
    expect(restored.state.session?.userId, 'user-42');
  });

  test('v2 rejects damaged or unbound records without refreshing them',
      () async {
    final values = InMemorySecureValueStore();
    final mac = RadishPlatformServices.forPlatform(RadishPlatformKind.macos,
        secureValues: values, preferences: InMemoryStringPreferenceStore());
    for (final value in ['{', jsonEncode(_session().toJson())]) {
      await values.write(SecureSessionStore.boundStorageKey, value);
      final restored = controller(mac.sessionStore);
      await restored.restore();
      expect(restored.state.isAnonymous, isTrue);
      expect(await values.read(SecureSessionStore.boundStorageKey), value);
    }
    expect(checks, 0);
    expect(refresh.calls, 0);
  });

  test('missing discovery never saves a target, attempt or browser request',
      () async {
    failure = InstanceDiscoveryFailure.unsupported;
    await auth.startLogin(
        onConfirmed: () async => fail('return target written'));
    expect(auth.state.lastErrorMessage, contains('未开放实例发现'));
    expect(gateway.lastAuthorizeUri, isNull);
    expect(await gateway.readAuthorizationAttempt(), isNull);
    failure = null;
    await auth.startLogin();
    expect((await gateway.readAuthorizationAttempt())?.instance, _original);
  });

  test(
      'cold callback checks state and exact issuer for both outcomes before consumption',
      () async {
    await auth.startLogin();
    final attempt = await gateway.readAuthorizationAttempt();
    auth = createAuth();
    for (final issuer in [
      null,
      '',
      'https://localhost:5000',
      'https://localhost:5000/ ',
      _moved.issuer
    ]) {
      await callback(issuer: issuer);
      await callback(issuer: issuer, error: 'access_denied', code: null);
    }
    await callback(state: 'wrong');
    await callback(state: ' ${attempt!.state}');
    await callback(code: null);
    await callback(error: 'access_denied');
    expect(await gateway.readAuthorizationAttempt(), same(attempt));
    expect(checks, 1);
    expect(exchange.calls, 0);
    await callback();
    expect(checks, 2);
    expect(exchange.calls, 1);
    expect((await store.read())?.instance, _original);
    expect(await gateway.readAuthorizationAttempt(), isNull);
    await callback();
    expect(exchange.calls, 1);
    expect(auth.state.lastErrorMessage, isNull);
  });

  test('a matching error consumes only that attempt and never redeems',
      () async {
    await auth.startLogin(returnContext: const {'tabIndex': 1});
    await callback(error: 'access_denied', code: null);
    expect(await gateway.readAuthorizationAttempt(), isNull);
    expect(auth.state.lastErrorMessage, contains('取消登录'));
    await callback();
    expect(exchange.calls, 0);
    await auth.startLogin();
    await callback();
    expect(sessions.state.isAuthenticated, isTrue);
    expect(sessions.takeLoginReturn(), isNull);
  });

  test('only the matching attempt may resume a page or return to a tab',
      () async {
    await auth.startLogin(returnContext: const {'tabIndex': 1});
    final old = auth.pageLogin;
    final previous = (await gateway.readAuthorizationAttempt())!;
    await callback(error: 'access_denied', code: null);
    await auth.startLogin(returnContext: const {'tabIndex': 4});
    final current = auth.pageLogin;
    final matches = <bool>[];
    sessions.addListener(() {
      matches.add(auth.canResumePageLogin(old));
      matches.add(auth.canResumePageLogin(current));
    });
    await callback(state: previous.state);
    expect(sessions.takeLoginReturn(), isNull);
    await callback();
    expect(matches, [false, true]);
    expect(auth.canResumePageLogin(current), isFalse);
    expect(sessions.takeLoginReturn(), {'tabIndex': 4});
    expect(sessions.takeLoginReturn(), isNull);
  });

  test(
      'replaced instance and old returned state cannot consume a newer attempt',
      () async {
    await auth.startLogin();
    final first = (await gateway.readAuthorizationAttempt())!;
    actual = _replaced;
    await callback();
    expect(exchange.calls, 0);
    expect(await gateway.readAuthorizationAttempt(), same(first));
    await auth.startLogin();
    final second = (await gateway.readAuthorizationAttempt())!;
    expect(second.instance, _replaced);
    await callback(state: first.state);
    expect(await gateway.readAuthorizationAttempt(), same(second));
    await callback();
    expect(exchange.calls, 1);
    expect(sessions.state.session?.instance, _replaced);
  });

  test('unbound, expired, future or redirected attempts cannot redeem',
      () async {
    await auth.startLogin();
    final valid = (await gateway.readAuthorizationAttempt())!;
    for (final (instance, offset, redirect) in [
      (null, 0, valid.redirectUri),
      (_original, -16, valid.redirectUri),
      (_original, 2, valid.redirectUri),
      (_original, 0, 'radish://oidc/elsewhere'),
    ]) {
      await gateway.writeAuthorizationAttempt(NativeOidcAuthorizationAttempt(
        instance: instance,
        state: valid.state,
        codeVerifier: valid.codeVerifier,
        redirectUri: redirect,
        startedAt: valid.startedAt.add(Duration(minutes: offset)),
      ));
      await callback();
      expect(await gateway.readAuthorizationAttempt(), isNotNull);
    }
    expect(exchange.calls, 0);
  });

  test(
      'late redemption cannot replace the next login even after returning to A',
      () async {
    await auth.startLogin(returnContext: const {'tabIndex': 1});
    exchange.pending = Completer<AuthSession>();
    final pending = callback();
    await exchange.started.future;
    await sessions.setSession(_session(instance: _replaced));
    await sessions.clearSession();
    await sessions.setSession(_session(instance: _original, token: 'new'));
    exchange.pending!.complete(_session(token: 'late'));
    await pending;
    expect(sessions.takeLoginReturn(), isNull);
    expect(sessions.state.session?.accessToken, 'new');
    expect((await store.read())?.accessToken, 'new');
  });

  test(
      'restore checks all instance fields before publishing or refreshing a session',
      () async {
    final original = _session(instance: _original);
    await store.write(original);
    for (final identity in [_replaced, _moved]) {
      actual = identity;
      final restored = controller(store);
      await restored.restore();
      expect(restored.state.isAnonymous, isTrue);
      expect(await restored.resolveAccessToken(), isNull);
      expect(await store.read(), same(original));
    }
    actual = _original;
    failure = InstanceDiscoveryFailure.timeout;
    final offline = controller(store);
    await offline.restore();
    expect(offline.state.isAnonymous, isTrue);
    expect(await store.read(), same(original));
    failure = null;
    final restored = controller(store);
    await restored.restore();
    expect(restored.state.isAuthenticated, isTrue);
    expect(refresh.calls, 0);
  });

  test(
      'failed refresh verification suspends without contacting the token endpoint',
      () async {
    await sessions.setSession(_session(instance: _original));
    actual = _replaced;
    await expectLater(sessions.resolveAccessToken(forceRefresh: true),
        throwsA(isA<SessionRefreshException>()));
    expect(refresh.calls, 0);
    expect(await sessions.resolveAccessToken(), isNull);
    expect(sessions.state.isAnonymous, isTrue);
    expect((await store.read())?.instance, _original);
  });

  test(
      'concurrent refresh verifies once, preserves identity and rejects unrelated stale credentials',
      () async {
    await sessions.setSession(_session(instance: _original));
    final result = await Future.wait([
      sessions.resolveAccessToken(forceRefresh: true),
      sessions.resolveAccessToken(forceRefresh: true),
    ]);
    expect(result, ['rotated', 'rotated']);
    expect(refresh.calls, 1);
    expect(checks, 1);
    expect((await store.read())?.instance, _original);
    expect(await sessions.resolveAccessToken(rejectedAccessToken: 'access'),
        'rotated');
    expect(await sessions.resolveAccessToken(rejectedAccessToken: 'unrelated'),
        isNull);
  });

  test('refresh cannot change the subject or replace the stored session',
      () async {
    await sessions.setSession(_session(instance: _original));
    refresh.pending = Completer<AuthSession>();
    final result = sessions.resolveAccessToken(forceRefresh: true);
    await refresh.started.future;
    refresh.pending!.complete(_session().copyWith(userId: 'other'));
    await expectLater(result, throwsA(isA<SessionRefreshException>()));
    expect(sessions.state.isAnonymous, isTrue);
    expect((await store.read())?.userId, 'user-42');
  });

  for (final invalid in [false, true]) {
    test(
        'late refresh cannot affect the next owner even with identical tokens (invalid=$invalid)',
        () async {
      final source = _session(instance: _original);
      await sessions.setSession(source);
      refresh.pending = Completer<AuthSession>();
      final result = sessions.resolveAccessToken(forceRefresh: true);
      await refresh.started.future;
      await sessions.clearSession();
      await sessions.setSession(_session(instance: _replaced));
      if (invalid) {
        refresh.pending!.completeError(const SessionRefreshException(
            'invalid_grant',
            invalidatesSession: true));
      } else {
        refresh.pending!.complete(_session(token: 'late'));
      }
      await expectLater(result, throwsA(isA<SessionRefreshException>()));
      expect(sessions.state.session?.instance, _replaced);
      expect((await store.read())?.instance, _replaced);
    });
  }

  test(
      'logout during a pending secure refresh write wins in memory and on disk',
      () async {
    final blocked = _BlockedStore();
    final active = controller(blocked);
    await active.restore();
    final result = active.resolveAccessToken(forceRefresh: true);
    await blocked.writing.future;
    final logout = active.clearSession();
    expect(await active.resolveAccessToken(), isNull);
    blocked.release.complete();
    await expectLater(result, throwsA(isA<SessionRefreshException>()));
    await logout;
    expect(active.state.isAnonymous, isTrue);
    expect(await blocked.read(), isNull);
  });

  test(
      'logout clears locally first and its late callback cannot cancel a new login',
      () async {
    await sessions.setSession(_session(instance: _original));
    await auth.startLogout();
    expect(sessions.state.isAnonymous, isTrue);
    final logoutState = gateway.lastLogoutUri!.queryParameters['state'];
    expect(logoutState, isNotEmpty);
    await auth.startLogin();
    gateway.setPendingCallback(NativeAuthCallbackPayload(
        type: NativeAuthCallbackType.logout, state: logoutState));
    await auth.consumePendingCallback();
    expect(auth.state.isOpeningLogin, isTrue);
    expect(await gateway.readAuthorizationAttempt(), isNotNull);
    await callback();
    expect(sessions.state.isAuthenticated, isTrue);
  });

  test(
      'instance replacement prevents browser logout but still clears local credentials',
      () async {
    await sessions.setSession(_session(instance: _original));
    actual = _replaced;
    await auth.startLogout();
    expect(gateway.lastLogoutUri, isNull);
    expect(await store.read(), isNull);
    expect(sessions.state.isAnonymous, isTrue);
  });
}
