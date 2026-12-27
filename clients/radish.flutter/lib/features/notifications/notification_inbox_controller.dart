import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../core/auth/session_controller.dart';
import '../../core/network/radish_api_client.dart';
import 'data/notification_repository.dart';

enum RadishNotificationLookupState {
  idle,
  loading,
  available,
  empty,
  error,
  stale
}

/// 一次登录只持有一份最近分组。面板和壳层共用写入状态与服务端摘要。
class NotificationInboxController extends ChangeNotifier {
  NotificationInboxController(this._session, this._repository)
      : _epoch = _session.sessionEpoch,
        _userId = _session.state.session?.userId;

  final SessionController _session;
  final NotificationRepository _repository;
  final int _epoch;
  final String? _userId;
  bool _disposed = false;
  int _requestId = 0;
  final Set<String> _writing = {};
  NotificationPage _page = const NotificationPage.empty();
  RadishNotificationLookupState _state = RadishNotificationLookupState.idle;

  bool get isCurrent =>
      !_disposed &&
      _session.sessionEpoch == _epoch &&
      _session.state.session?.userId == _userId &&
      _session.state.isAuthenticated;
  RadishNotificationLookupState get state => _state;
  List<NotificationListItem> get items => _page.notifications;
  NotificationSummary get summary => _page.summary;
  bool isWriting(String groupId) => _writing.contains(groupId);

  // 即使分组编号相同，刷新后最新事件或其可用目标也可能已经改变。
  bool contains(NotificationListItem item) => isCurrent && items.contains(item);

  Future<void> refresh() async {
    if (!isCurrent) return;
    final request = ++_requestId;
    _state = RadishNotificationLookupState.loading;
    notifyListeners();
    try {
      final page = await _repository.getNotifications(
        accessToken: _session.state.session!.accessToken,
      );
      if (!isCurrent || request != _requestId) return;
      if (page.summary.revision < summary.revision) {
        throw const FormatException('收件箱版本已过期');
      }
      _page = page;
      _state = items.isEmpty
          ? RadishNotificationLookupState.empty
          : RadishNotificationLookupState.available;
    } catch (_) {
      if (!isCurrent || request != _requestId) return;
      _state = items.isEmpty
          ? RadishNotificationLookupState.error
          : RadishNotificationLookupState.stale;
    }
    notifyListeners();
  }

  Future<String?> markAsRead(NotificationListItem item) async {
    if (!contains(item)) return '通知已更新，请重新查看';
    if (item.isRead) return null;
    if (!_writing.add(item.groupId)) return '正在标记已读';
    notifyListeners();
    try {
      final result = await _repository.markGroupAsRead(
        accessToken: _session.state.session!.accessToken,
        groupId: item.groupId,
      );
      if (!isCurrent) return null;
      // 0 行可能是其他端已经读过，也可能已失去访问权限。只重读，绝不重发写入。
      if (result.affectedRows == 0 ||
          result.summary.revision < summary.revision ||
          !items.any((row) => row.sameEvent(item))) {
        if (result.summary.revision > summary.revision) {
          _page =
              NotificationPage(notifications: items, summary: result.summary);
        }
        await refresh();
        if (!isCurrent) return null;
        return _state == RadishNotificationLookupState.available &&
                items.any((row) => row.sameEvent(item) && row.isRead)
            ? null
            : '未确认已读，请刷新通知';
      }
      _page = NotificationPage(
        summary: result.summary,
        notifications: [
          for (final row in items)
            if (row.sameEvent(item)) row.asRead() else row,
        ],
      );
      return null;
    } on RadishApiClientException catch (error) {
      return error.message;
    } on FormatException {
      return '通知已读状态返回格式异常';
    } on TimeoutException {
      return '请求超时，请刷新通知核对状态';
    } on IOException {
      return '网络连接失败，请刷新通知核对状态';
    } finally {
      _writing.remove(item.groupId);
      if (isCurrent) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
