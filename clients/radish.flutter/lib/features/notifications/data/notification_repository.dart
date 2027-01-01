import '../../../core/network/radish_api_client.dart';
import '../../../core/network/radish_api_endpoints.dart';
import '../../forum/data/forum_models.dart';

abstract interface class NotificationRepository {
  Future<NotificationPage> getNotifications({
    required String accessToken,
    int pageSize = 20,
  });

  Future<NotificationReadResult> markGroupAsRead({
    required String accessToken,
    required String groupId,
  });
}

class EmptyNotificationRepository implements NotificationRepository {
  const EmptyNotificationRepository();

  @override
  Future<NotificationPage> getNotifications({
    required String accessToken,
    int pageSize = 20,
  }) async =>
      const NotificationPage.empty();

  @override
  Future<NotificationReadResult> markGroupAsRead({
    required String accessToken,
    required String groupId,
  }) async {
    throw const RadishApiClientException('通知已读状态暂时不可用');
  }
}

class HttpNotificationRepository implements NotificationRepository {
  const HttpNotificationRepository({
    required this.apiClient,
    required this.endpoints,
  });

  final RadishApiClient apiClient;
  final RadishApiEndpoints endpoints;

  @override
  Future<NotificationPage> getNotifications({
    required String accessToken,
    int pageSize = 20,
  }) async {
    final token = accessToken.trim();
    if (token.isEmpty) {
      throw const RadishApiClientException('请先登录后再查看通知');
    }

    return apiClient.get(
      uri: endpoints.resolveApi(
        '/api/v1/Notification/GetInbox',
        queryParameters: {'pageSize': pageSize.clamp(1, 50).toString()},
      ),
      bearerToken: token,
      decode: NotificationPage.fromJson,
    );
  }

  @override
  Future<NotificationReadResult> markGroupAsRead({
    required String accessToken,
    required String groupId,
  }) async {
    final token = accessToken.trim();
    if (token.isEmpty) {
      throw const RadishApiClientException('请先登录后再标记通知已读');
    }
    final id = _positiveId(groupId);
    if (id == null) {
      throw const RadishApiClientException('通知分组 ID 无效');
    }

    return apiClient.put(
      uri: endpoints.resolveApi('/api/v1/Notification/MarkInboxGroupsAsRead'),
      bearerToken: token,
      body: {
        'groupIds': [id]
      },
      decode: NotificationReadResult.fromJson,
    );
  }
}

class NotificationSummary {
  const NotificationSummary({
    required this.revision,
    required this.unreadGroupCount,
    required this.unreadOccurrenceCount,
  });

  factory NotificationSummary.fromJson(Object? json) {
    final map = _object(json);
    return NotificationSummary(
      revision: _count(map['voRevision']),
      unreadGroupCount: _count(map['voUnreadGroupCount']),
      unreadOccurrenceCount: _count(map['voUnreadOccurrenceCount']),
    );
  }

  final int revision;
  final int unreadGroupCount;
  final int unreadOccurrenceCount;
}

class NotificationReadResult {
  const NotificationReadResult(
      {required this.affectedRows, required this.summary});

  factory NotificationReadResult.fromJson(Object? json) {
    final map = _object(json);
    return NotificationReadResult(
      affectedRows: _count(map['voAffectedRows']),
      summary: NotificationSummary.fromJson(map['voSummary']),
    );
  }

  final int affectedRows;
  final NotificationSummary summary;
}

class NotificationPage {
  const NotificationPage({required this.notifications, required this.summary});

  const NotificationPage.empty()
      : notifications = const [],
        summary = const NotificationSummary(
            revision: 0, unreadGroupCount: 0, unreadOccurrenceCount: 0);

  factory NotificationPage.fromJson(Object? json) {
    final map = _object(json);
    final items = map['voItems'];
    if (items is! List) {
      throw const FormatException('缺少通知分组列表');
    }
    final notifications =
        items.map(NotificationListItem.fromJson).toList(growable: false);
    if (notifications.map((item) => item.groupId).toSet().length !=
        notifications.length) {
      throw const FormatException('通知分组重复');
    }
    return NotificationPage(
      notifications: notifications,
      summary: NotificationSummary.fromJson(map['voSummary']),
    );
  }

  final List<NotificationListItem> notifications;
  final NotificationSummary summary;
}

class NotificationListItem {
  const NotificationListItem({
    required this.groupId,
    required this.latestNotificationId,
    required this.title,
    required this.typeLabel,
    required this.isRead,
    required this.occurrenceCount,
    this.content,
    this.createdAt,
    this.forumTarget,
  });

  factory NotificationListItem.fromJson(Object? json) {
    final map = _object(json);
    final groupId = _positiveId(map['voGroupId']);
    final eventId = _positiveId(map['voLatestNotificationId']);
    final isRead = map['voIsRead'];
    final total = _count(map['voOccurrenceCount']);
    final unread = _count(map['voUnreadOccurrenceCount']);
    if (groupId == null ||
        eventId == null ||
        isRead is! bool ||
        unread > total ||
        isRead != (unread == 0)) {
      throw const FormatException('通知分组信息无效');
    }
    final title = _text(map['voTitle']) ?? '通知';
    return NotificationListItem(
      groupId: groupId,
      latestNotificationId: eventId,
      title: title,
      content: _text(map['voContent']),
      typeLabel: _typeLabel(_text(map['voKind'])),
      createdAt: _text(map['voLastOccurredAtUtc']),
      isRead: isRead,
      occurrenceCount: total,
      forumTarget: _forumTarget(map['voTarget'], title),
    );
  }

  final String groupId;
  final String latestNotificationId;
  final String title;
  final String? content;
  final String typeLabel;
  final String? createdAt;
  final bool isRead;
  final int occurrenceCount;
  final ForumDetailHandoffTarget? forumTarget;

  bool sameEvent(NotificationListItem other) =>
      groupId == other.groupId &&
      latestNotificationId == other.latestNotificationId;

  NotificationListItem asRead() => NotificationListItem(
        groupId: groupId,
        latestNotificationId: latestNotificationId,
        title: title,
        content: content,
        typeLabel: typeLabel,
        createdAt: createdAt,
        isRead: true,
        occurrenceCount: occurrenceCount,
        forumTarget: forumTarget,
      );
}

// 仅信任服务端为当前收件人裁决的目标。业务编号、旧扩展字段和正文均不能补全导航。
ForumDetailHandoffTarget? _forumTarget(Object? value, String title) {
  if (value is! Map ||
      value['voKind'] != 'ForumPost' ||
      value['voUnavailableReason'] != null) {
    return null;
  }

  final publicId = _text(value['voPostPublicId']);
  if (publicId != null && !RegExp(r'^pst_[a-zA-Z0-9_-]+$').hasMatch(publicId)) {
    return null;
  }
  final postId = publicId ?? _positiveId(value['voPostId']);
  final commentId = _positiveId(value['voCommentId']);
  if (postId == null || (value['voCommentId'] != null && commentId == null)) {
    return null;
  }
  return ForumDetailHandoffTarget(
    postId: postId,
    commentId: commentId,
    initialTitle: title,
    source: ForumDetailHandoffSource.notification,
  );
}

Map<Object?, Object?> _object(Object? json) {
  if (json is Map) return json;
  throw const FormatException('通知响应格式无效');
}

String? _text(Object? value) {
  if (value is! String) return null;
  final text = value.trim();
  return text.isEmpty ? null : text;
}

// Native 直接读取十进制 Int64 文本。禁止经 double 取整或接受带符号、指数形式的 ID。
String? _positiveId(Object? value) {
  final text = value is int ? value.toString() : _text(value);
  if (text == null ||
      !RegExp(r'^[1-9][0-9]*$').hasMatch(text) ||
      int.tryParse(text) == null) {
    return null;
  }
  return text;
}

int _count(Object? value) {
  final text = value is int ? value.toString() : _text(value);
  if (text != null && RegExp(r'^[0-9]+$').hasMatch(text)) {
    final count = int.tryParse(text);
    if (count != null) return count;
  }
  throw const FormatException('通知计数或版本无效');
}

String _typeLabel(String? kind) => switch (kind) {
      'PostCommented' => '帖子评论',
      'CommentReplied' => '评论回复',
      'PostLiked' => '帖子获赞',
      'PostQuickReplied' => '轻回应',
      'CommentLiked' => '评论获赞',
      'Mentioned' => '提及',
      'GodComment' => '神评',
      'Sofa' => '抢沙发',
      'System' || 'SystemAnnouncement' => '系统',
      _ => '站内通知',
    };
