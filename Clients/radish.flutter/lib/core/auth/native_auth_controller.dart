import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:crypto/crypto.dart';

import '../config/app_environment.dart';
import '../network/native_instance_discovery.dart';
import 'authorization_code_exchange_service.dart';
import 'native_auth_gateway.dart';
import 'session_controller.dart';

enum NativeAuthStatus {
  idle,
  verifyingInstance,
  openingLogin,
  redeemingCode,
  openingLogout,
}

class NativeAuthState {
  const NativeAuthState._({
    required this.status,
    this.lastErrorMessage,
  });

  const NativeAuthState.idle({
    String? lastErrorMessage,
  }) : this._(
          status: NativeAuthStatus.idle,
          lastErrorMessage: lastErrorMessage,
        );

  const NativeAuthState.openingLogin()
      : this._(
          status: NativeAuthStatus.openingLogin,
        );

  const NativeAuthState.verifyingInstance()
      : this._(status: NativeAuthStatus.verifyingInstance);

  const NativeAuthState.redeemingCode()
      : this._(
          status: NativeAuthStatus.redeemingCode,
        );

  const NativeAuthState.openingLogout()
      : this._(
          status: NativeAuthStatus.openingLogout,
        );

  final NativeAuthStatus status;
  final String? lastErrorMessage;

  bool get isIdle => status == NativeAuthStatus.idle;

  bool get isBusy => status != NativeAuthStatus.idle;

  bool get isOpeningLogin => status == NativeAuthStatus.openingLogin;

  bool get isRedeemingCode => status == NativeAuthStatus.redeemingCode;

  bool get isOpeningLogout => status == NativeAuthStatus.openingLogout;
}

class NativeAuthController extends ChangeNotifier {
  static const _authorizationAttemptTtl = Duration(minutes: 15);

  NativeAuthController({
    required AppEnvironment environment,
    required SessionController sessionController,
    required NativeAuthGateway gateway,
    required AuthorizationCodeExchangeService exchangeService,
    Future<bool> Function()? confirmLogin,
  })  : _environment = environment,
        _sessionController = sessionController,
        _gateway = gateway,
        _exchangeService = exchangeService,
        _confirmLogin = confirmLogin;

  final AppEnvironment _environment;
  final SessionController _sessionController;
  final NativeAuthGateway _gateway;
  final AuthorizationCodeExchangeService _exchangeService;
  final Future<bool> Function()? _confirmLogin;
  bool _preparingLogin = false;
  bool _switchingServer = false;
  String? _logoutState;
  Object? _pageLogin;
  String? _pageLoginState;
  bool get _instanceBound => _sessionController.verifyInstance != null;

  // 页面只持有进程内标记，不能获得 OIDC state 或 verifier。
  Object? get pageLogin => _pageLogin;

  bool canResumePageLogin(Object? marker) =>
      !_instanceBound ||
      (marker != null &&
          identical(marker, _pageLogin) &&
          _state.isRedeemingCode);

  NativeAuthState _state = const NativeAuthState.idle();
  Future<void>? _consumeFuture;
  bool _callbackSignaled = false;

  NativeAuthState get state => _state;

  bool get requiresServerConfirmation => _confirmLogin != null;

  // 与登录、换码和恢复前台的回调互斥。切换成功后旧控制器永久停用。
  bool beginServerSwitch() {
    if (_switchingServer ||
        _preparingLogin ||
        _state.isBusy ||
        _consumeFuture != null ||
        !_sessionController.canSwitchServer) {
      return false;
    }
    _switchingServer = true;
    return true;
  }

  void cancelServerSwitch() {
    _switchingServer = false;
    _resumeSignaledCallback();
  }

  void dismissError() {
    if (_state.lastErrorMessage == null || _state.lastErrorMessage!.isEmpty) {
      return;
    }

    _state = const NativeAuthState.idle();
    notifyListeners();
  }

  Future<void> startLogin({
    Future<void> Function()? onConfirmed,
    Map<String, Object?>? returnContext,
  }) async {
    if (_switchingServer || _state.isBusy || _preparingLogin) return;
    if (_instanceBound &&
        (_consumeFuture != null || !_sessionController.canStartLogin)) {
      return;
    }
    final epoch = _sessionController.sessionEpoch;
    ServerIdentity? instance;
    _preparingLogin = true;
    try {
      final confirm = _confirmLogin;
      if (confirm != null &&
          (!await confirm() ||
              !_sessionController.state.isAnonymous ||
              _state.isBusy)) {
        return;
      }
      final verify = _sessionController.verifyInstance;
      if (verify != null) {
        _state = const NativeAuthState.verifyingInstance();
        notifyListeners();
        try {
          instance = await verify();
        } on InstanceDiscoveryFailure catch (error) {
          _state = NativeAuthState.idle(
            lastErrorMessage: error == InstanceDiscoveryFailure.unsupported
                ? '当前服务器未开放实例发现，暂时无法登录。'
                : '无法验证当前服务器，请检查服务器配置和网络后重试。',
          );
          notifyListeners();
          return;
        }
        _state = const NativeAuthState.idle();
        if (!_isCurrentGuest(epoch)) {
          notifyListeners();
          return;
        }
        _logoutState = null;
      }
      if (onConfirmed != null) {
        try {
          await onConfirmed();
        } on Exception {
          _state = const NativeAuthState.idle(
            lastErrorMessage: '无法保存登录后的返回位置，请重试。',
          );
          notifyListeners();
          return;
        }
      }
      if (_state.isBusy ||
          (_instanceBound && !_isCurrentGuest(epoch)) ||
          (confirm != null && !_sessionController.state.isAnonymous)) {
        if (_instanceBound) notifyListeners();
        return;
      }
      await _openBrowserForLogin(instance, epoch, returnContext);
    } finally {
      _preparingLogin = false;
      _resumeSignaledCallback();
    }
  }

  Future<void> _openBrowserForLogin(ServerIdentity? instance, int epoch,
      Map<String, Object?>? returnContext) async {
    _state = const NativeAuthState.openingLogin();
    notifyListeners();

    try {
      final attempt = _createAuthorizationAttempt(instance, returnContext);
      await _gateway.writeAuthorizationAttempt(attempt);
      if (_instanceBound && !_isCurrentGuest(epoch)) {
        await _gateway.clearAuthorizationAttempt();
        _state = const NativeAuthState.idle();
        notifyListeners();
        return;
      }
      await _gateway.openAuthorizeUrl(_buildAuthorizeUri(attempt));
      if (_instanceBound) {
        _pageLogin = Object();
        _pageLoginState = attempt.state;
      }
    } catch (_) {
      try {
        await _gateway.clearAuthorizationAttempt();
      } catch (_) {
        // The visible start failure remains authoritative even when cleanup fails.
      }
      _state = const NativeAuthState.idle(
        lastErrorMessage: '无法打开浏览器登录流程。',
      );
      notifyListeners();
    }
  }

  Future<void> startLogout() async {
    if (_switchingServer ||
        _state.isBusy ||
        (_instanceBound && _preparingLogin)) {
      return;
    }

    _state = const NativeAuthState.openingLogout();
    notifyListeners();

    final instance = _sessionController.state.session?.instance;
    var authorizationAttemptCleanupFailed = false;
    try {
      await _gateway.clearAuthorizationAttempt();
    } catch (_) {
      authorizationAttemptCleanupFailed = true;
    }

    var browserLogoutFailed = false;
    if (!_instanceBound) {
      try {
        await _gateway.openLogoutUrl(_buildLogoutUri());
      } catch (_) {
        browserLogoutFailed = true;
      }
    }

    try {
      await _sessionController.clearSession();
    } catch (_) {
      _state = const NativeAuthState.idle(
        lastErrorMessage: '无法清除本地登录会话。',
      );
      notifyListeners();
      _resumeSignaledCallback();
      return;
    }

    final verify = _sessionController.verifyInstance;
    if (verify != null) {
      final epoch = _sessionController.sessionEpoch;
      try {
        if (instance != null &&
            instance == await verify() &&
            _isCurrentGuest(epoch)) {
          _logoutState = _createRandomBase64Url();
          await _gateway.openLogoutUrl(_buildLogoutUri());
        } else {
          browserLogoutFailed = true;
        }
      } catch (_) {
        _logoutState = null;
        browserLogoutFailed = true;
      }
    }

    if (authorizationAttemptCleanupFailed) {
      try {
        await _gateway.clearAuthorizationAttempt();
        authorizationAttemptCleanupFailed = false;
      } catch (_) {
        // The local session is already cleared. Keep the cleanup failure
        // visible so a stale authorization attempt is never treated as a
        // successful logout boundary.
      }
    }

    _state = NativeAuthState.idle(
      lastErrorMessage: switch ((
        authorizationAttemptCleanupFailed,
        browserLogoutFailed,
      )) {
        (true, _) => '本地登录已退出，但登录尝试清理失败。',
        (false, true) => '本地登录已退出，但无法打开浏览器退出流程。',
        (false, false) => null,
      },
    );
    notifyListeners();
    _resumeSignaledCallback();
  }

  // macOS 已在前台时不一定再有 resumed。启动尚未恢复时由壳层首次读取。
  void onCallbackAvailable() {
    if (!_instanceBound || _sessionController.state.isRestoring) return;
    _callbackSignaled = true;
    _resumeSignaledCallback();
  }

  void _resumeSignaledCallback() {
    if (_callbackSignaled) unawaited(consumePendingCallback());
  }

  bool get _callbackBlocked =>
      _switchingServer ||
      (_instanceBound && (_preparingLogin || _state.isOpeningLogout));

  Future<void> consumePendingCallback() {
    if (_callbackBlocked) return Future.value();
    return _consumeFuture ??= _drainPendingCallbacks();
  }

  Future<void> _drainPendingCallbacks() async {
    try {
      do {
        final signaled = _callbackSignaled;
        _callbackSignaled = false;
        await _consumePendingCallback(signaled: signaled);
        // 已发出的 take 可能先于新回调返回空值。合并期间信号，串行再取一次。
      } while (_callbackSignaled && !_callbackBlocked);
    } finally {
      _consumeFuture = null;
    }
  }

  Future<void> _consumePendingCallback({required bool signaled}) async {
    final epoch = _sessionController.sessionEpoch;
    final waitingForKeychain = _sessionController.state.waitingForKeychain;
    NativeAuthCallbackPayload? callback;
    try {
      callback = await _gateway.takePendingCallback();
    } on Exception {
      if (!_instanceBound) rethrow;
      _state = const NativeAuthState.idle(
        lastErrorMessage: '无法读取登录回调，请重试。',
      );
      notifyListeners();
      return;
    }
    if (_instanceBound &&
        (waitingForKeychain || epoch != _sessionController.sessionEpoch)) {
      return;
    }
    if (callback == null) {
      // 通知可能晚于前台检查。空通知不等于用户取消了浏览器登录。
      if (signaled || _callbackSignaled) return;
      if (_state.isOpeningLogin) {
        _state = const NativeAuthState.idle(
          lastErrorMessage: '浏览器返回应用前，登录已取消。',
        );
        notifyListeners();
        return;
      }

      if (_state.isOpeningLogout) {
        _state = const NativeAuthState.idle();
        notifyListeners();
      }
      return;
    }

    if (callback.type == NativeAuthCallbackType.logout) {
      if (_instanceBound) {
        if (_logoutState != null && callback.state == _logoutState) {
          _logoutState = null;
        }
        return;
      }
      if (!_state.isIdle || _state.lastErrorMessage != null) {
        _state = const NativeAuthState.idle();
        notifyListeners();
      }
      return;
    }

    if (_instanceBound && !_isCurrentGuest(epoch)) return;
    NativeOidcAuthorizationAttempt? attempt;
    try {
      attempt = _instanceBound
          ? await _gateway.readAuthorizationAttempt()
          : await _gateway.takeAuthorizationAttempt();
    } on Exception {
      if (!_instanceBound) rethrow;
      _state = const NativeAuthState.idle(
        lastErrorMessage: '无法读取本机登录尝试，请重新登录。',
      );
      notifyListeners();
      return;
    }
    if (!_isValidAuthorizationAttempt(attempt)) {
      _state = const NativeAuthState.idle(
        lastErrorMessage: '找不到对应的登录尝试，或登录尝试已经过期。',
      );
      notifyListeners();
      return;
    }

    final callbackState =
        _instanceBound ? callback.state : callback.state?.trim();
    if (attempt == null ||
        callbackState != attempt.state ||
        (_instanceBound && !_matchesBoundCallback(callback, attempt))) {
      _state = const NativeAuthState.idle(
        lastErrorMessage: '登录回调校验失败，请重新登录。',
      );
      notifyListeners();
      return;
    }

    final verify = _sessionController.verifyInstance;
    if (verify != null) {
      try {
        if (await verify() != attempt.instance ||
            !_isCurrentGuest(epoch) ||
            !_isValidAuthorizationAttempt(attempt)) {
          throw InstanceDiscoveryFailure.issuerMismatch;
        }
        // 同一窗口只允许一个消费流程。核验期间禁止开始下一次登录。
        final current = await _gateway.readAuthorizationAttempt();
        if (current == null ||
            current.state != attempt.state ||
            current.instance != attempt.instance ||
            !_isCurrentGuest(epoch)) {
          throw InstanceDiscoveryFailure.issuerMismatch;
        }
        await _gateway.clearAuthorizationAttempt();
        if (callback.error != null) {
          _pageLogin = null;
          _pageLoginState = null;
        }
      } on InstanceDiscoveryFailure {
        _state = const NativeAuthState.idle(
          lastErrorMessage: '无法确认授权时的服务器，请重新登录。',
        );
        notifyListeners();
        return;
      } on Exception {
        _state = const NativeAuthState.idle(
          lastErrorMessage: '无法安全完成登录尝试，请重新登录。',
        );
        notifyListeners();
        return;
      }
      if (!_isCurrentGuest(epoch)) return;
    }

    final callbackError = callback.error?.trim();
    if (callbackError != null && callbackError.isNotEmpty) {
      _state = NativeAuthState.idle(
        lastErrorMessage: _buildCallbackErrorMessage(
          callbackError,
        ),
      );
      notifyListeners();
      return;
    }

    final code = callback.code?.trim();
    if (code == null || code.isEmpty) {
      _state = const NativeAuthState.idle(
        lastErrorMessage: '登录回调缺少授权码。',
      );
      notifyListeners();
      return;
    }

    _state = const NativeAuthState.redeemingCode();
    notifyListeners();

    try {
      final session = await _exchangeService.redeemAuthorizationCode(
        code: code,
        redirectUri: _environment.nativeOidcRedirectUri,
        codeVerifier: attempt.codeVerifier,
      );
      if (_instanceBound && !_isCurrentGuest(epoch)) {
        _state = const NativeAuthState.idle();
        notifyListeners();
        return;
      }
      if (_pageLoginState != attempt.state) _pageLogin = null;
      await _sessionController.setSession(
        _instanceBound ? session.copyWith(instance: attempt.instance) : session,
        loginReturn: _instanceBound ? attempt.returnContext : null,
      );
      _state = const NativeAuthState.idle();
    } on AuthorizationCodeExchangeException catch (error) {
      _state = NativeAuthState.idle(
        lastErrorMessage: error.message,
      );
    } catch (_) {
      _state = const NativeAuthState.idle(
        lastErrorMessage: '无法完成本次登录回调。',
      );
    } finally {
      _pageLogin = null;
      _pageLoginState = null;
    }

    notifyListeners();
  }

  bool _isCurrentGuest(int epoch) =>
      _sessionController.sessionEpoch == epoch &&
      _sessionController.canStartLogin;

  bool _matchesBoundCallback(NativeAuthCallbackPayload callback,
      NativeOidcAuthorizationAttempt attempt) {
    if (attempt.instance == null ||
        callback.issuer != attempt.instance!.issuer ||
        (callback.code == null) == (callback.error == null)) {
      return false;
    }
    final value = callback.code ?? callback.error!;
    return value.isNotEmpty && value.trim() == value;
  }

  NativeOidcAuthorizationAttempt _createAuthorizationAttempt(
      ServerIdentity? instance, Map<String, Object?>? returnContext) {
    final state = _createRandomBase64Url();
    final codeVerifier = _createRandomBase64Url();
    return NativeOidcAuthorizationAttempt(
      state: state,
      codeVerifier: codeVerifier,
      redirectUri: _environment.nativeOidcRedirectUri,
      startedAt: DateTime.now().toUtc(),
      instance: instance,
      returnContext: instance == null ? null : returnContext,
    );
  }

  String _createRandomBase64Url() {
    final random = Random.secure();
    final bytes = List<int>.generate(32, (_) => random.nextInt(256));
    return base64Url.encode(bytes).replaceAll('=', '');
  }

  bool _isValidAuthorizationAttempt(NativeOidcAuthorizationAttempt? attempt) {
    if (attempt == null ||
        attempt.redirectUri != _environment.nativeOidcRedirectUri) {
      return false;
    }

    final age = DateTime.now().toUtc().difference(attempt.startedAt);
    return !age.isNegative && age <= _authorizationAttemptTtl;
  }

  Uri _buildAuthorizeUri(NativeOidcAuthorizationAttempt attempt) {
    final uri = Uri.parse('${_environment.authBaseUrl}/connect/authorize');
    final challenge = base64Url
        .encode(sha256.convert(utf8.encode(attempt.codeVerifier)).bytes)
        .replaceAll('=', '');
    return uri.replace(
      queryParameters: {
        ...uri.queryParameters,
        'client_id': _environment.oidcClientId,
        'response_type': 'code',
        'redirect_uri': _environment.nativeOidcRedirectUri,
        'scope': _environment.oidcScopes,
        'state': attempt.state,
        'code_challenge': challenge,
        'code_challenge_method': 'S256',
      },
    );
  }

  Uri _buildLogoutUri() {
    final uri = Uri.parse('${_environment.authBaseUrl}/connect/endsession');
    return uri.replace(
      queryParameters: {
        ...uri.queryParameters,
        'client_id': _environment.oidcClientId,
        'post_logout_redirect_uri':
            _environment.nativeOidcPostLogoutRedirectUri,
        if (_logoutState != null) 'state': _logoutState!,
      },
    );
  }

  String _buildCallbackErrorMessage(
    String error,
  ) {
    final normalizedError = error.trim();

    return switch (normalizedError) {
      'access_denied' => '已在浏览器中取消登录。',
      'login_required' => '浏览器登录会话已失效，请重新登录。',
      'server_error' => '身份服务暂时无法完成登录，请重试。',
      _ => '浏览器登录未完成，请重新登录。',
    };
  }
}
