import 'package:flutter_test/flutter_test.dart';
import 'package:radish_flutter/core/config/app_environment.dart';
import 'package:radish_flutter/core/network/radish_api_client.dart';
import 'package:radish_flutter/core/network/radish_api_endpoints.dart';
import 'package:radish_flutter/features/forum/data/forum_models.dart';
import 'package:radish_flutter/features/notifications/data/notification_repository.dart';

const _groupId = '2042219067430928384';
const _eventId = '2042219067430928385';
const _commentId = '2042219067430928999';
const _publicId = 'pst_0123456789abcdef0123456789abcdef';
const _summary = {
  'voRevision': '2042219067430928387',
  'voUnreadGroupCount': '1',
  'voUnreadOccurrenceCount': '1',
};
const _target = {
  'voKind': 'ForumPost',
  'voPostPublicId': _publicId,
  'voPostId': '100',
  'voCommentId': _commentId,
};
const _comment = <String, Object?>{
  'voGroupId': _groupId,
  'voLatestNotificationId': _eventId,
  'voCategory': 'Discussion',
  'voKind': 'PostCommented',
  'voTitle': '帖子被评论',
  'voContent': '有人评论了你的帖子。',
  'voLastOccurredAtUtc': '2026-12-17T08:31:00Z',
  'voIsRead': false,
  'voOccurrenceCount': '1',
  'voUnreadOccurrenceCount': '1',
  'voTarget': _target,
};

void main() {
  late _RecordingClient client;
  late HttpNotificationRepository repository;

  setUp(() {
    client = _RecordingClient();
    repository = HttpNotificationRepository(
      apiClient: client,
      endpoints: const RadishApiEndpoints(AppEnvironment.development()),
    );
  });

  test('reads the structured PostCommented target from the inbox', () async {
    final page = await repository.getNotifications(accessToken: ' token ');
    expect(client.requests.single.path, '/api/v1/Notification/GetInbox');
    expect(client.requests.single.queryParameters, {'pageSize': '20'});
    expect(client.bearerToken, 'token');
    final item = page.notifications.single;
    expect(item.groupId, _groupId);
    expect(item.latestNotificationId, _eventId);
    expect(item.title, '帖子被评论');
    expect(item.content, '有人评论了你的帖子。');
    expect(item.typeLabel, '帖子评论');
    expect(item.createdAt, '2026-12-17T08:31:00Z');
    expect(item.isRead, isFalse);
    expect(item.forumTarget?.postId, _publicId);
    expect(item.forumTarget?.commentId, _commentId);
    expect(item.forumTarget?.initialTitle, item.title);
    expect(item.forumTarget?.source, ForumDetailHandoffSource.notification);
    expect(page.summary.revision, 2042219067430928387);
    expect(page.summary.unreadGroupCount, 1);
  });

  test('only public or numeric post identifiers in the target are usable', () {
    for (final id in [_publicId, _groupId]) {
      final item = NotificationListItem.fromJson({
        ..._comment,
        'voTarget': {
          'voKind': 'ForumPost',
          if (id == _publicId) 'voPostPublicId': id else 'voPostId': id,
        },
      });
      expect(item.forumTarget?.postId, id);
      expect(item.forumTarget?.commentId, isNull);
    }
  });

  test(
      'a denied, deleted, unsupported or invalid target never uses legacy navigation',
      () {
    for (final target in <Object?>[
      null,
      'forum',
      <String, Object?>{},
      {
        ..._target,
        'voKind': 'None',
        'voUnavailableReason': 'Notification.Target.Deleted'
      },
      {..._target, 'voUnavailableReason': 'Notification.Target.Forbidden'},
      {..._target, 'voKind': 'UserProfile'},
      {..._target, 'voCommentId': '-1'},
      {..._target, 'voPostPublicId': 'pst_x/../y'},
      {'voKind': 'ForumPost', 'voPostId': 9007199254740992.0},
      {'voKind': 'ForumPost', 'voPostId': '0'},
    ]) {
      final item = NotificationListItem.fromJson({
        ..._comment,
        'voTarget': target,
        'voBusinessId': '100',
        'voExtData': {'app': 'forum', 'postId': '100'},
        'voNotification': {'voExtData': '{"app":"forum","postId":"100"}'},
      });
      expect(item.forumTarget, isNull, reason: target.toString());
      expect(item.title, '帖子被评论');
    }
  });

  test(
      'preserves group ordering and aggregate counts independently of page size',
      () {
    final page = NotificationPage.fromJson({
      'voItems': [
        {
          ..._comment,
          'voGroupId': 1001,
          'voLatestNotificationId': 2001,
          'voKind': 'System',
          'voTarget': null,
          'voIsRead': true,
          'voUnreadOccurrenceCount': '0'
        },
        {
          ..._comment,
          'voKind': 'PostLiked',
          'voOccurrenceCount': '8',
          'voUnreadOccurrenceCount': '3'
        },
      ],
      'voSummary': {
        ..._summary,
        'voUnreadGroupCount': '25',
        'voUnreadOccurrenceCount': '40'
      },
    });
    expect(page.notifications.map((item) => item.groupId), ['1001', _groupId]);
    expect(page.notifications.first.isRead, isTrue);
    expect(page.notifications.first.forumTarget, isNull);
    expect(page.notifications.last.occurrenceCount, 8);
    expect(page.summary.unreadGroupCount, 25);
    expect(page.summary.unreadOccurrenceCount, 40);
  });

  test('empty page succeeds, old and malformed pages fail without fallback',
      () async {
    client.response = {'voItems': [], 'voSummary': _summary};
    final page =
        await repository.getNotifications(accessToken: 't', pageSize: 90);
    expect(page.notifications, isEmpty);
    expect(client.requests.single.queryParameters, {'pageSize': '50'});
    for (final value in <Object?>[
      null,
      {
        'data': [_comment]
      },
      {'voItems': []},
      {'voItems': null, 'voSummary': _summary},
      {
        'voItems': [_comment, _comment],
        'voSummary': _summary
      },
      for (final id in [null, 0, '1.2', '9223372036854775808', 1.0])
        {
          'voItems': [
            {..._comment, 'voGroupId': id}
          ],
          'voSummary': _summary
        },
    ]) {
      client.requests.clear();
      client.response = value;
      await expectLater(
          repository.getNotifications(accessToken: 't'), throwsFormatException);
      expect(client.requests.single.path, endsWith('/GetInbox'));
    }
  });

  test('marks exactly one group and accepts a multi-event receipt', () async {
    client.response = {'voAffectedRows': 3, 'voSummary': _summary};
    final receipt = await repository.markGroupAsRead(
        accessToken: ' token ', groupId: _groupId);
    expect(client.requests.single.path,
        '/api/v1/Notification/MarkInboxGroupsAsRead');
    expect(client.bearerToken, 'token');
    expect(client.body, {
      'groupIds': [_groupId]
    });
    expect(receipt.affectedRows, 3);
    expect(receipt.summary.revision, 2042219067430928387);
  });

  test(
      'invalid read inputs never send and malformed receipts never count as success',
      () async {
    for (final id in ['', '-2', '0', '01', '1e4', 'not-id']) {
      await expectLater(
          repository.markGroupAsRead(accessToken: 'token', groupId: id),
          throwsA(isA<RadishApiClientException>()));
    }
    await expectLater(repository.getNotifications(accessToken: ' '),
        throwsA(isA<RadishApiClientException>()));
    await expectLater(
        repository.markGroupAsRead(accessToken: ' ', groupId: _groupId),
        throwsA(isA<RadishApiClientException>()));
    expect(client.requests, isEmpty);
    for (final value in <Object?>[
      1,
      null,
      {'voAffectedRows': 1},
      {'voAffectedRows': -1, 'voSummary': _summary}
    ]) {
      client.response = value;
      client.requests.clear();
      await expectLater(
          repository.markGroupAsRead(accessToken: 't', groupId: _groupId),
          throwsFormatException);
      expect(client.requests.single.path, endsWith('/MarkInboxGroupsAsRead'));
    }
  });

  test('transport and status errors never trigger legacy reads or writes',
      () async {
    for (final status in [401, 403, 404, 503]) {
      final error = RadishApiClientException('失败', statusCode: status);
      client.failure = error;
      client.requests.clear();
      await expectLater(
          repository.getNotifications(accessToken: 't'), throwsA(same(error)));
      await expectLater(
          repository.markGroupAsRead(accessToken: 't', groupId: _groupId),
          throwsA(same(error)));
      expect(client.requests.map((uri) => uri.path.split('/').last),
          ['GetInbox', 'MarkInboxGroupsAsRead']);
    }
  });
}

class _RecordingClient implements RadishApiClient {
  final requests = <Uri>[];
  Object? response = {
    'voItems': [_comment],
    'voSummary': _summary
  };
  Exception? failure;
  Object? body;
  String? bearerToken;

  @override
  Future<T> get<T>(
      {required Uri uri,
      required JsonFactory<T> decode,
      String? bearerToken}) async {
    requests.add(uri);
    this.bearerToken = bearerToken;
    if (failure != null) throw failure!;
    return decode(response);
  }

  @override
  Future<T> put<T>(
      {required Uri uri,
      required Object? body,
      required JsonFactory<T> decode,
      String? bearerToken}) async {
    requests.add(uri);
    this.bearerToken = bearerToken;
    this.body = body;
    if (failure != null) throw failure!;
    return decode(response);
  }

  @override
  Future<T> post<T>(
          {required Uri uri,
          required Object? body,
          required JsonFactory<T> decode,
          String? bearerToken}) =>
      throw UnimplementedError();
}
