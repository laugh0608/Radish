import 'package:flutter/foundation.dart';

import '../network/native_instance_discovery.dart';
import 'session_refresh_service.dart';
import 'session_store.dart';

enum SessionStatus {
  restoring,
  anonymous,
  authenticated,
}

class SessionState {
  const SessionState._({
    required this.status,
    this.session,
    this.lastErrorMessage,
  });

  const SessionState.restoring()
      : this._(
          status: SessionStatus.restoring,
        );

  const SessionState.anonymous({
    String? lastErrorMessage,
  }) : this._(
          status: SessionStatus.anonymous,
          lastErrorMessage: lastErrorMessage,
        );

  const SessionState.authenticated(AuthSession session)
      : this._(
          status: SessionStatus.authenticated,
          session: session,
        );

  const SessionState.authenticatedWithIssue(
    AuthSession session, {
    required String lastErrorMessage,
  }) : this._(
          status: SessionStatus.authenticated,
          session: session,
          lastErrorMessage: lastErrorMessage,
        );

  final SessionStatus status;
  final AuthSession? session;
  final String? lastErrorMessage;

  bool get isRestoring => status == SessionStatus.restoring;

  bool get isAnonymous => status == SessionStatus.anonymous;

  bool get isAuthenticated => status == SessionStatus.authenticated;
}

class SessionController extends ChangeNotifier {
  SessionController({
    required SessionStore sessionStore,
    required SessionRefreshService refreshService,
    this.verifyInstance,
    DateTime Function()? utcNow,
    this.refreshBeforeExpiry = const Duration(seconds: 30),
  })  : _sessionStore = sessionStore,
        _refreshService = refreshService,
        _utcNow = utcNow ?? _systemUtcNow;

  final SessionStore _sessionStore;
  final SessionRefreshService _refreshService;
  final DateTime Function() _utcNow;
  final Duration refreshBeforeExpiry;
  final Future<ServerIdentity> Function()? verifyInstance;

  SessionState _state = const SessionState.restoring();
  Future<void>? _restoreFuture;
  Future<AuthSession>? _refreshFuture;
  AuthSession? _refreshSource;
  String? _previousAccessToken;
  Future<void> _lastMutation = Future.value();
  bool _changingOwner = false;
  int _sessionEpoch = 0;
  Map<String, Object?>? _loginReturn;

  SessionState get state => _state;
  int get sessionEpoch => _sessionEpoch;
  bool get canSwitchServer =>
      _state.isAnonymous && !_changingOwner && _refreshFuture == null;

  Map<String, Object?>? takeLoginReturn() {
    final context = _loginReturn;
    _loginReturn = null;
    return context;
  }

  // 先撤销旧请求的归属，再串行修改同一个钥匙串记录。迟到的写入不能越过退出。
  int _invalidateRequests() {
    _loginReturn = null;
    _previousAccessToken = null;
    _refreshSource = null;
    return ++_sessionEpoch;
  }

  Future<void> _persist(int epoch, Future<void> Function() change) {
    if (verifyInstance == null) return change();
    final operation = _lastMutation.then((_) async {
      if (epoch == _sessionEpoch) await change();
    });
    // 调用方等待原操作并处理异常，后续操作只等待它结束。
    _lastMutation = operation.then<void>((_) {}, onError: (Object _) {});
    return operation;
  }

  Future<void> restore() {
    return _restoreFuture ??= _restore();
  }

  Future<void> _changeOwner(AuthSession? session,
      {String? error, Map<String, Object?>? loginReturn}) async {
    final epoch = _invalidateRequests();
    _changingOwner = true;
    try {
      await _persist(
          epoch,
          session == null
              ? _sessionStore.clear
              : () => _sessionStore.write(session));
    } finally {
      if (epoch == _sessionEpoch) _changingOwner = false;
    }
    if (epoch != _sessionEpoch) return;
    _loginReturn = loginReturn;
    _state = session == null
        ? SessionState.anonymous(lastErrorMessage: error)
        : SessionState.authenticated(session);
    notifyListeners();
  }

  Future<void> setSession(AuthSession session,
      {Map<String, Object?>? loginReturn}) async {
    if (verifyInstance != null && session.instance == null) {
      throw StateError('会话缺少已验证的实例归属');
    }
    await _changeOwner(session, loginReturn: loginReturn);
  }

  Future<void> clearSession() => _changeOwner(null);

  Future<String?> resolveAccessToken({
    String? rejectedAccessToken,
    bool forceRefresh = false,
  }) async {
    final session = _state.session;
    if (session == null ||
        !_state.isAuthenticated ||
        (verifyInstance != null && _changingOwner)) {
      return null;
    }

    final normalizedRejectedToken = rejectedAccessToken?.trim();
    if (normalizedRejectedToken != null &&
        normalizedRejectedToken.isNotEmpty &&
        normalizedRejectedToken != session.accessToken) {
      if (verifyInstance != null &&
          normalizedRejectedToken != _previousAccessToken) {
        return null;
      }
      return session.accessToken;
    }

    if (!forceRefresh && !_expiresSoon(session)) {
      return session.accessToken;
    }

    final epoch = _sessionEpoch;
    try {
      final refreshedSession = await _refreshSession(session);
      if (verifyInstance != null && epoch != _sessionEpoch) return null;
      return refreshedSession.accessToken;
    } on SessionRefreshException catch (error) {
      if (epoch == _sessionEpoch) {
        await _applyRefreshFailure(error, sourceSession: session);
      }
      rethrow;
    }
  }

  Future<void> _restore() async {
    final epoch = _sessionEpoch;
    final verify = verifyInstance;
    AuthSession? session;
    try {
      session = await _sessionStore.read();
      if (epoch != _sessionEpoch) return;
      if (session != null &&
          verify != null &&
          (session.instance == null || session.instance != await verify())) {
        throw InstanceDiscoveryFailure.issuerMismatch;
      }
    } on InstanceDiscoveryFailure {
      if (epoch == _sessionEpoch) _suspendSession();
      return;
    } on Exception {
      if (verify == null) rethrow;
      if (epoch == _sessionEpoch) {
        _state = const SessionState.anonymous(
          lastErrorMessage: '无法读取本机登录会话，请重新登录。',
        );
        notifyListeners();
      }
      return;
    }
    if (epoch != _sessionEpoch) return;

    if (session == null) {
      _state = const SessionState.anonymous();
      notifyListeners();
      return;
    }

    _state = SessionState.authenticated(session);
    if (!_expiresSoon(session)) {
      notifyListeners();
      return;
    }

    try {
      await _refreshSession(session, justVerified: verify != null);
    } on SessionRefreshException catch (error) {
      if (epoch == _sessionEpoch) {
        await _applyRefreshFailure(error, sourceSession: session);
      }
    }
  }

  bool _expiresSoon(AuthSession session) {
    final refreshAt = _utcNow().toUtc().add(refreshBeforeExpiry);
    return !session.expiresAt.toUtc().isAfter(refreshAt);
  }

  void _suspendSession([String? reason]) {
    _invalidateRequests();
    _state = SessionState.anonymous(
      lastErrorMessage: reason ?? '无法确认原登录服务器的身份，已暂停会话。请检查服务器后重新登录。',
    );
    notifyListeners();
  }

  Future<AuthSession> _refreshSession(AuthSession sourceSession,
      {bool justVerified = false}) {
    final currentRefresh = _refreshFuture;
    if (currentRefresh != null && identical(_refreshSource, sourceSession)) {
      return currentRefresh;
    }

    late final Future<AuthSession> refreshFuture;
    refreshFuture =
        _performRefresh(sourceSession, justVerified).whenComplete(() {
      if (identical(_refreshFuture, refreshFuture)) {
        _refreshFuture = null;
        _refreshSource = null;
      }
    });
    _refreshSource = sourceSession;
    _refreshFuture = refreshFuture;
    return refreshFuture;
  }

  Future<AuthSession> _performRefresh(
      AuthSession sourceSession, bool justVerified) async {
    final sourceEpoch = _sessionEpoch;
    final verify = verifyInstance;
    if (verify != null && !justVerified) {
      try {
        if (sourceSession.instance != await verify()) {
          throw InstanceDiscoveryFailure.issuerMismatch;
        }
      } on InstanceDiscoveryFailure {
        if (sourceEpoch == _sessionEpoch) _suspendSession();
        throw const SessionRefreshException('无法复验登录服务器。');
      }
      if (sourceEpoch != _sessionEpoch) {
        throw const SessionRefreshException('登录会话已变更。');
      }
    }
    AuthSession refreshedSession;
    try {
      refreshedSession = await _refreshService.refresh(sourceSession);
    } on SessionRefreshException {
      rethrow;
    } on Exception {
      if (verify == null) rethrow;
      throw const SessionRefreshException('无法连接登录服务器，请稍后重试。');
    }
    final currentSession = _state.session;

    if (sourceEpoch != _sessionEpoch ||
        currentSession == null ||
        currentSession.accessToken != sourceSession.accessToken) {
      if (verify == null && currentSession != null && _state.isAuthenticated) {
        return currentSession;
      }

      throw const SessionRefreshException('登录会话已变更。');
    }

    if (verify != null) {
      if (sourceSession.userId != refreshedSession.userId ||
          (refreshedSession.instance != null &&
              refreshedSession.instance != sourceSession.instance)) {
        _suspendSession('刷新后的账户或服务器不匹配，请重新登录。');
        throw const SessionRefreshException('刷新后的账户或服务器不匹配。');
      }
      refreshedSession =
          refreshedSession.copyWith(instance: sourceSession.instance);
    }
    try {
      await _persist(sourceEpoch, () => _sessionStore.write(refreshedSession));
    } on Exception {
      if (verify == null) rethrow;
      if (sourceEpoch == _sessionEpoch) {
        _suspendSession('无法保存刷新后的会话，请重新登录。');
      }
      throw const SessionRefreshException('无法保存刷新后的会话。');
    }
    if (sourceEpoch != _sessionEpoch) {
      throw const SessionRefreshException('登录会话已变更。');
    }
    if (verify != null) _previousAccessToken = sourceSession.accessToken;
    _state = SessionState.authenticated(refreshedSession);
    notifyListeners();
    return refreshedSession;
  }

  Future<void> _applyRefreshFailure(
    SessionRefreshException error, {
    required AuthSession sourceSession,
  }) async {
    final currentSession = _state.session;
    if (currentSession == null || !identical(currentSession, sourceSession)) {
      return;
    }

    if (error.invalidatesSession) {
      final epoch = _sessionEpoch;
      try {
        await _changeOwner(null, error: error.message);
      } on Exception {
        if (verifyInstance == null) rethrow;
        if (_sessionEpoch == epoch + 1) {
          _suspendSession('会话已失效，但本机记录清理失败，请重新登录。');
        }
      }
      return;
    }
    _state = SessionState.authenticatedWithIssue(
      currentSession,
      lastErrorMessage: error.message,
    );
    notifyListeners();
  }

  static DateTime _systemUtcNow() => DateTime.now().toUtc();
}
