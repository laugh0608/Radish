import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:radish_flutter/core/auth/session_controller.dart';
import 'package:radish_flutter/core/auth/session_refresh_service.dart';
import 'package:radish_flutter/core/auth/session_store.dart';
import 'package:radish_flutter/core/config/app_environment.dart';
import 'package:radish_flutter/features/notifications/data/notification_repository.dart';
import 'package:radish_flutter/features/notifications/notification_inbox_controller.dart';

const _item = NotificationListItem(
  groupId: '101',
  latestNotificationId: '201',
  title: '帖子获赞',
  typeLabel: '帖子获赞',
  isRead: false,
  occurrenceCount: 5,
);

NotificationSummary _summary(int revision, {bool read = false}) =>
    NotificationSummary(
      revision: revision,
      unreadGroupCount: read ? 0 : 1,
      unreadOccurrenceCount: read ? 0 : 3,
    );

NotificationPage _page(int revision, {bool read = false}) => NotificationPage(
      notifications: [read ? _item.asRead() : _item],
      summary: _summary(revision, read: read),
    );

class _Repository implements NotificationRepository {
  int reads = 0;
  final writes = <String>[];
  Future<NotificationPage> Function() load = () async => _page(1);
  Future<NotificationReadResult> Function() save = () async =>
      NotificationReadResult(affectedRows: 3, summary: _summary(2, read: true));

  @override
  Future<NotificationPage> getNotifications(
      {required String accessToken, int pageSize = 20}) {
    ++reads;
    return load();
  }

  @override
  Future<NotificationReadResult> markGroupAsRead(
      {required String accessToken, required String groupId}) {
    writes.add(groupId);
    return save();
  }
}

void main() {
  late SessionController session;
  late _Repository repository;
  late NotificationInboxController inbox;

  Future<void> signIn(String user) => session.setSession(AuthSession(
        accessToken: 'token-$user',
        refreshToken: 'refresh',
        userId: user,
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      ));

  setUp(() async {
    session = SessionController(
      sessionStore: InMemorySessionStore(),
      refreshService: const SessionRefreshService(
          environment: AppEnvironment.development()),
    );
    await signIn('a');
    repository = _Repository();
    inbox = NotificationInboxController(session, repository);
    await inbox.refresh();
  });
  tearDown(() {
    inbox.dispose();
    session.dispose();
  });

  test(
      'single group consumes one receipt for multiple events even on double tap',
      () async {
    final write = inbox.markAsRead(_item);
    expect(inbox.isWriting('101'), isTrue);
    expect(await inbox.markAsRead(_item), isNotNull);
    expect(await write, isNull);
    expect(inbox.items.single.isRead, isTrue);
    expect(inbox.summary.unreadGroupCount, 0);
    expect(inbox.summary.unreadOccurrenceCount, 0);
    expect(inbox.items.single.occurrenceCount, 5);
    expect(await inbox.markAsRead(inbox.items.single), isNull);
    expect(repository.writes, ['101']);
  });

  test(
      'zero affected rows require a fresh matching read state, never a second write',
      () async {
    repository.save = () async => NotificationReadResult(
        affectedRows: 0, summary: _summary(2, read: true));
    repository.load = () async => _page(2, read: true);
    expect(await inbox.markAsRead(_item), isNull);
    expect(inbox.items.single.isRead, isTrue);
    expect(repository.reads, 2);
    expect(repository.writes, ['101']);
  });

  test('an old reconciliation cannot override a newer receipt or claim success',
      () async {
    repository.save = () async =>
        NotificationReadResult(affectedRows: 0, summary: _summary(5));
    repository.load = () async => _page(4, read: true);
    expect(await inbox.markAsRead(_item), contains('未确认'));
    expect(inbox.state, RadishNotificationLookupState.stale);
    expect(inbox.summary.revision, 5);
    expect(inbox.items.single.isRead, isFalse);
    expect(repository.writes, ['101']);
  });

  test('new event in the same group is not marked by a late receipt', () async {
    final pending = Completer<NotificationReadResult>();
    repository.save = () => pending.future;
    final write = inbox.markAsRead(_item);
    repository.load = () async => NotificationPage(
          notifications: const [
            NotificationListItem(
              groupId: '101',
              latestNotificationId: '202',
              title: '新的赞',
              typeLabel: '帖子获赞',
              isRead: false,
              occurrenceCount: 6,
            )
          ],
          summary: _summary(3),
        );
    await inbox.refresh();
    pending.complete(NotificationReadResult(
        affectedRows: 3, summary: _summary(2, read: true)));
    expect(await write, isNotNull);
    expect(inbox.summary.revision, 3);
    expect(inbox.items.single.latestNotificationId, '202');
    expect(inbox.items.single.isRead, isFalse);
    expect(repository.writes, ['101']);
  });

  test('late read cannot overwrite a successful write or a newer refresh',
      () async {
    final pending = Completer<NotificationPage>();
    repository.load = () => pending.future;
    final read = inbox.refresh();
    await inbox.markAsRead(_item);
    pending.complete(_page(1));
    await read;
    expect(inbox.items.single.isRead, isTrue);
    expect(inbox.summary.revision, 2);
    final older = Completer<NotificationPage>();
    repository.load = () => older.future;
    final oldRead = inbox.refresh();
    repository.load = () async => _page(3, read: true);
    await inbox.refresh();
    older.completeError(const FormatException('late'));
    await oldRead;
    expect(inbox.state, RadishNotificationLookupState.available);
    expect(inbox.summary.revision, 3);
  });

  test(
      'logout and login invalidate reads and writes even without an instance selector',
      () async {
    final pending = Completer<NotificationPage>();
    final receipt = Completer<NotificationReadResult>();
    repository.load = () => pending.future;
    repository.save = () => receipt.future;
    var updates = 0;
    inbox.addListener(() => updates++);
    final oldRead = inbox.refresh();
    final oldWrite = inbox.markAsRead(_item);
    await session.clearSession();
    await signIn('b');
    final before = updates;
    pending.complete(_page(3, read: true));
    receipt.complete(NotificationReadResult(
        affectedRows: 3, summary: _summary(2, read: true)));
    await oldRead;
    await oldWrite;
    expect(updates, before);
    expect(inbox.isCurrent, isFalse);
    expect(inbox.contains(_item), isFalse);
    expect(await inbox.markAsRead(_item), isNotNull);
    expect(repository.writes, ['101']);
  });

  test('write errors leave state untouched and explicit retry possible',
      () async {
    for (final error in [
      TimeoutException('timeout'),
      const HttpException('offline'),
      const FormatException('invalid')
    ]) {
      repository.save = () async => throw error;
      expect(await inbox.markAsRead(_item), isNotNull);
      expect(inbox.items.single.isRead, isFalse);
      expect(inbox.summary.revision, 1);
      expect(inbox.isWriting('101'), isFalse);
    }
    expect(repository.writes, hasLength(3));
  });
}
