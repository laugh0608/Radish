import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:crypto/crypto.dart';

import '../config/app_environment.dart';
import 'authorization_code_exchange_service.dart';
import 'native_auth_gateway.dart';
import 'session_controller.dart';

enum NativeAuthStatus {
  idle,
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

  NativeAuthState _state = const NativeAuthState.idle();
  Future<void>? _consumeFuture;

  NativeAuthState get state => _state;

  bool get requiresServerConfirmation => _confirmLogin != null;

  void dismissError() {
    if (_state.lastErrorMessage == null || _state.lastErrorMessage!.isEmpty) {
      return;
    }

    _state = const NativeAuthState.idle();
    notifyListeners();
  }

  Future<void> startLogin({Future<void> Function()? onConfirmed}) async {
    if (_state.isBusy || _preparingLogin) return;
    _preparingLogin = true;
    try {
      final confirm = _confirmLogin;
      if (confirm != null &&
          (!await confirm() ||
              !_sessionController.state.isAnonymous ||
              _state.isBusy)) {
        return;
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
          (confirm != null && !_sessionController.state.isAnonymous)) {
        return;
      }
    } finally {
      _preparingLogin = false;
    }

    _state = const NativeAuthState.openingLogin();
    notifyListeners();

    try {
      final attempt = _createAuthorizationAttempt();
      await _gateway.writeAuthorizationAttempt(attempt);
      await _gateway.openAuthorizeUrl(_buildAuthorizeUri(attempt));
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
    if (_state.isBusy) {
      return;
    }

    _state = const NativeAuthState.openingLogout();
    notifyListeners();

    var authorizationAttemptCleanupFailed = false;
    try {
      await _gateway.clearAuthorizationAttempt();
    } catch (_) {
      authorizationAttemptCleanupFailed = true;
    }

    var browserLogoutFailed = false;
    try {
      await _gateway.openLogoutUrl(_buildLogoutUri());
    } catch (_) {
      browserLogoutFailed = true;
    }

    try {
      await _sessionController.clearSession();
    } catch (_) {
      _state = const NativeAuthState.idle(
        lastErrorMessage: '无法清除本地登录会话。',
      );
      notifyListeners();
      return;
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
  }

  Future<void> consumePendingCallback() {
    return _consumeFuture ??=
        _consumePendingCallback().whenComplete(() => _consumeFuture = null);
  }

  Future<void> _consumePendingCallback() async {
    final callback = await _gateway.takePendingCallback();
    if (callback == null) {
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
      if (!_state.isIdle || _state.lastErrorMessage != null) {
        _state = const NativeAuthState.idle();
        notifyListeners();
      }
      return;
    }

    final attempt = await _gateway.takeAuthorizationAttempt();
    if (!_isValidAuthorizationAttempt(attempt)) {
      _state = const NativeAuthState.idle(
        lastErrorMessage: '找不到对应的登录尝试，或登录尝试已经过期。',
      );
      notifyListeners();
      return;
    }

    final callbackState = callback.state?.trim();
    if (callbackState == null || callbackState != attempt!.state) {
      _state = const NativeAuthState.idle(
        lastErrorMessage: '登录回调校验失败，请重新登录。',
      );
      notifyListeners();
      return;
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
      await _sessionController.setSession(session);
      _state = const NativeAuthState.idle();
    } on AuthorizationCodeExchangeException catch (error) {
      _state = NativeAuthState.idle(
        lastErrorMessage: error.message,
      );
    } catch (_) {
      _state = const NativeAuthState.idle(
        lastErrorMessage: '无法完成本次登录回调。',
      );
    }

    notifyListeners();
  }

  NativeOidcAuthorizationAttempt _createAuthorizationAttempt() {
    final state = _createRandomBase64Url();
    final codeVerifier = _createRandomBase64Url();
    return NativeOidcAuthorizationAttempt(
      state: state,
      codeVerifier: codeVerifier,
      redirectUri: _environment.nativeOidcRedirectUri,
      startedAt: DateTime.now().toUtc(),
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
