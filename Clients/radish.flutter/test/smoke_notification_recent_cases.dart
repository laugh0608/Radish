part of 'smoke_test.dart';

Future<SessionController> _pumpNotificationShell(
  WidgetTester tester,
  NotificationRepository notificationRepository,
) async {
  final sessionController = SessionController(
    sessionStore: InMemorySessionStore(
      initialSession: AuthSession(
        accessToken: _buildJwt(
          userId: 'user-42',
          expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
        ),
        refreshToken: 'refresh-token',
        userId: 'user-42',
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      ),
    ),
    refreshService: _FakeSessionRefreshService.missing(),
  );

  await tester.pumpWidget(
    RadishApp(
      environment: const AppEnvironment.development(),
      sessionController: sessionController,
      authController: _buildAuthController(sessionController),
      discoverRepository: _FakeDiscoverRepository(),
      docsRepository: _FakeDocsRepository(),
      forumRepository: _SeededBigIdForumRepository(),
      profileRepository: _FakeProfileRepository(),
      followUpStore: InMemoryForumFollowUpStore(),
      notificationRepository: notificationRepository,
    ),
  );

  await tester.pump();
  await tester.pumpAndSettle();

  return sessionController;
}

void registerSmokeNotificationRecentCases() {
  for (final (width, scale) in [
    (360.0, 1.0),
    (390.0, 1.6),
    (800.0, 1.0),
    (1200.0, 1.0),
  ]) {
    testWidgets(
        'notification metadata stays visible at $width width, $scale scale',
        (tester) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final timestamp =
          DateTime(2026, 1, 2, 0, 4, 56, 789).toUtc().toIso8601String();
      final repository = _MutableForumNotificationRepository()
        ..notifications = [
          NotificationListItem(
            groupId: '201',
            latestNotificationId: '301',
            title: '这是一条很长的帖子标题' * 8,
            content: '有人评论了你的帖子。' * 8,
            typeLabel: '帖子评论',
            createdAt: timestamp,
            occurrenceCount: 123,
            isRead: false,
            forumTarget: _commentNotification.forumTarget,
          ),
        ];
      await _pumpNotificationShell(tester, repository);
      await _openNotificationList(tester);

      expect(find.text('未读 1 组（123 条）'), findsOneWidget);
      // 被省略的文字仍可通过 find.textContaining 和无障碍语义找到。
      for (final label in ['查看评论', '帖子评论 · 未读', '01-02 00:04', '合计 123 条']) {
        final finder = find.textContaining(label);
        final paragraph = tester.renderObject<RenderParagraph>(finder);
        expect(paragraph.didExceedMaxLines, isFalse, reason: label);
        expect(finder.hitTestable(), findsOneWidget);
      }
      expect(find.textContaining(timestamp), findsNothing);
      await tester.tap(find.textContaining('查看评论'));
      await tester.pumpAndSettle();
      expect(repository.markedReadGroupIds, ['201']);
      expect(find.text('Big id root comment'), findsOneWidget);
    });
  }

  testWidgets(
      'notification metadata omits missing or invalid time without losing actions',
      (tester) async {
    final repository = _MutableForumNotificationRepository()
      ..notifications = const [
        NotificationListItem(
          groupId: '202',
          latestNotificationId: '302',
          title: '帖子收到轻回应',
          typeLabel: '轻回应',
          createdAt: 'invalid-timestamp',
          occurrenceCount: 1,
          isRead: true,
          forumTarget: ForumDetailHandoffTarget(
            postId: '2042219067430928384',
            source: ForumDetailHandoffSource.notification,
          ),
        ),
        NotificationListItem(
          groupId: '203',
          latestNotificationId: '303',
          title: '系统维护',
          typeLabel: '系统',
          occurrenceCount: 1,
          isRead: false,
        ),
      ];
    await _pumpNotificationShell(tester, repository);
    await _openNotificationList(tester);
    expect(find.textContaining('invalid-timestamp'), findsNothing);
    expect(find.textContaining('轻回应 · 已读'), findsOneWidget);
    expect(find.textContaining('系统 · 未读'), findsOneWidget);
    expect(find.textContaining('查看帖子').hitTestable(), findsOneWidget);
    expect(find.textContaining('查看评论'), findsNothing);
    expect(find.text('只读'), findsOneWidget);
  });

  testWidgets('pending notification handoff opens shared native forum detail',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final followUpStore = InMemoryForumFollowUpStore(
      initialPendingHandoff: const ForumDetailHandoffTarget(
        postId: '2042219067430928384',
        source: ForumDetailHandoffSource.notification,
        initialTitle: 'Native discover wiring plan',
      ),
    );
    final sessionController = SessionController(
      sessionStore: InMemorySessionStore(),
      refreshService: _FakeSessionRefreshService.missing(),
    );

    await tester.pumpWidget(
      RadishApp(
        environment: const AppEnvironment.development(),
        sessionController: sessionController,
        authController: _buildAuthController(sessionController),
        discoverRepository: _SeededBigIdDiscoverRepository(),
        docsRepository: _FakeDocsRepository(),
        forumRepository: _SeededBigIdForumRepository(),
        profileRepository: _FakeProfileRepository(),
        followUpStore: followUpStore,
      ),
    );

    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('帖子详情'), findsWidgets);
    expect(find.text('/forum/post/2042219067430928384'), findsOneWidget);
    expect(find.text('通知回流'), findsWidgets);
  });

  testWidgets('recent forum notification list opens shared native detail',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final sessionController = SessionController(
      sessionStore: InMemorySessionStore(
        initialSession: AuthSession(
          accessToken: _buildJwt(
            userId: 'user-42',
            expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
          ),
          refreshToken: 'refresh-token',
          userId: 'user-42',
          expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
        ),
      ),
      refreshService: _FakeSessionRefreshService.missing(),
    );

    await tester.pumpWidget(
      RadishApp(
        environment: const AppEnvironment.development(),
        sessionController: sessionController,
        authController: _buildAuthController(sessionController),
        discoverRepository: _FakeDiscoverRepository(),
        docsRepository: _FakeDocsRepository(),
        forumRepository: _SeededBigIdForumRepository(),
        profileRepository: _FakeProfileRepository(),
        followUpStore: InMemoryForumFollowUpStore(),
        notificationRepository: _MutableForumNotificationRepository()
          ..notifications = const [
            NotificationListItem(
              groupId: '200',
              latestNotificationId: '300',
              title: '系统维护',
              typeLabel: '系统',
              occurrenceCount: 1,
              isRead: false,
            ),
            _commentNotification,
            NotificationListItem(
              groupId: '202',
              latestNotificationId: '302',
              title: '帖子收到轻回应',
              typeLabel: '轻回应',
              occurrenceCount: 3,
              isRead: true,
              forumTarget: ForumDetailHandoffTarget(
                postId: '2042219067430928384',
                source: ForumDetailHandoffSource.notification,
              ),
            ),
          ],
      ),
    );

    await tester.pump();
    await tester.pumpAndSettle();

    await tester.tap(find.text('我的').last);
    await tester.pumpAndSettle();
    expect(find.text('已登录用户 user-42'), findsOneWidget);
    await _openNotificationMenu(tester);
    expect(find.text('通知 3 条'), findsOneWidget);

    await tester.tap(find.text('查看通知'));
    await tester.pumpAndSettle();

    expect(find.textContaining('未读 2 组（2 条）'), findsOneWidget);
    expect(find.textContaining('合计 3 条'), findsOneWidget);
    expect(find.text('系统维护'), findsOneWidget);
    expect(find.text('只读'), findsOneWidget);
    expect(find.text('帖子被评论'), findsOneWidget);
    expect(find.text('帖子收到轻回应'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, '标记已读'), findsNWidgets(2));

    await tester.tap(find.widgetWithText(FilledButton, '标记已读').first);
    await tester.pumpAndSettle();

    expect(find.textContaining('未读 1 组（1 条）'), findsOneWidget);
    expect(find.textContaining('系统 · 已读'), findsOneWidget);
    expect(find.text('只读'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, '标记已读'), findsOneWidget);

    await tester.tap(find.text('帖子被评论'));
    await tester.pumpAndSettle();

    expect(find.text('帖子详情'), findsWidgets);
    expect(find.text('/forum/post/2042219067430928384'), findsOneWidget);
    expect(find.text('通知回流'), findsWidgets);
    expect(find.text('Big id root comment'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('已登录用户 user-42'), findsOneWidget);
    await _openNotificationMenu(tester);
    expect(find.text('通知 3 条'), findsOneWidget);
  });

  testWidgets('opening unread forum notification marks it read before detail',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final notificationRepository = _MutableForumNotificationRepository()
      ..notifications = const [_commentNotification];
    await _pumpNotificationShell(tester, notificationRepository);

    await tester.tap(find.text('我的').last);
    await tester.pumpAndSettle();
    await _openNotificationList(tester);

    expect(find.text('帖子被评论'), findsOneWidget);
    expect(find.textContaining('评论 · 未读'), findsOneWidget);

    await tester.tap(find.text('帖子被评论'));
    await tester.pumpAndSettle();

    expect(notificationRepository.markedReadGroupIds, ['201']);
    expect(find.text('帖子详情'), findsWidgets);
    expect(find.text('通知回流'), findsWidgets);
    expect(find.text('Big id root comment'), findsOneWidget);
  });

  testWidgets('forum notification opens detail when auto mark read fails',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final notificationRepository = _MutableForumNotificationRepository()
      ..markAsReadError = const RadishApiClientException('已读接口不可用')
      ..notifications = const [_commentNotification];
    await _pumpNotificationShell(tester, notificationRepository);

    await tester.tap(find.text('我的').last);
    await tester.pumpAndSettle();
    await _openNotificationList(tester);
    await tester.tap(find.text('帖子被评论'));
    await tester.pumpAndSettle();

    expect(notificationRepository.markedReadGroupIds, ['201']);
    expect(find.text('帖子详情'), findsWidgets);
    expect(find.text('通知回流'), findsWidgets);
    expect(
      find.text('通知已打开，标记已读失败：已读接口不可用'),
      findsOneWidget,
    );
  });

  testWidgets('forum notification chip explains failure empty and refresh',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final notificationRepository = _MutableForumNotificationRepository()
      ..error = StateError('notification service unavailable');
    await _pumpNotificationShell(tester, notificationRepository);

    await _openNotificationMenu(tester);
    expect(find.text('通知刷新失败'), findsOneWidget);
    expect(find.text('刷新通知'), findsOneWidget);
    expect(notificationRepository.callCount, 1);

    notificationRepository.error = null;
    await tester.tap(find.text('刷新通知'));
    await tester.pump();
    await tester.pumpAndSettle();

    await _openNotificationMenu(tester);
    expect(find.text('暂无通知'), findsOneWidget);
    expect(find.text('刷新通知'), findsOneWidget);
    expect(notificationRepository.callCount, 2);

    notificationRepository.notifications = const [_commentNotification];
    await tester.tap(find.text('刷新通知'));
    await tester.pump();
    await tester.pumpAndSettle();

    await _openNotificationMenu(tester);
    expect(find.text('通知 1 条'), findsOneWidget);
    expect(notificationRepository.callCount, 3);

    await tester.tap(find.text('查看通知'));
    await tester.pumpAndSettle();

    expect(find.text('帖子被评论'), findsOneWidget);

    await tester.tap(find.text('帖子被评论'));
    await tester.pumpAndSettle();

    expect(find.text('帖子详情'), findsWidgets);
    expect(find.text('/forum/post/2042219067430928384'), findsOneWidget);
    expect(find.text('通知回流'), findsWidgets);
  });

  testWidgets(
      'manual notification read blocks duplicate opens and allows an explicit retry',
      (tester) async {
    final pending = Completer<void>();
    final repository = _MutableForumNotificationRepository()
      ..notifications = const [_commentNotification]
      ..pendingWrite = pending
      ..markAsReadError = const RadishApiClientException('已读失败');
    await _pumpNotificationShell(tester, repository);
    await _openNotificationList(tester);
    await tester.tap(find.text('标记已读'));
    await tester.pump();
    expect(find.text('正在标记'), findsOneWidget);
    await tester.tap(find.text('帖子被评论'));
    await tester.pump();
    expect(repository.markedReadGroupIds, ['201']);
    expect(find.text('帖子详情'), findsNothing);
    pending.complete();
    await tester.pumpAndSettle();
    expect(find.text('已读失败'), findsOneWidget);
    expect(find.textContaining('评论 · 未读'), findsOneWidget);
    repository.markAsReadError = null;
    await tester.tap(find.text('标记已读'));
    await tester.pumpAndSettle();
    expect(find.textContaining('评论 · 已读'), findsOneWidget);
    expect(find.text('标记已读'), findsNothing);
    expect(find.textContaining('未读 0 组'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await _openNotificationList(tester);
    await tester.tap(find.text('帖子被评论'));
    await tester.pumpAndSettle();
    expect(find.text('通知回流'), findsWidgets);
    expect(repository.markedReadGroupIds, ['201', '201']);
  });

  testWidgets(
      'a retired unbound session closes its notification sheet and drops the late write',
      (tester) async {
    final pending = Completer<void>();
    final repository = _MutableForumNotificationRepository()
      ..notifications = const [_commentNotification]
      ..pendingWrite = pending;
    final session = await _pumpNotificationShell(tester, repository);
    await _openNotificationList(tester);
    await tester.tap(find.text('标记已读'));
    await tester.pump();
    await session.clearSession();
    await tester.pumpAndSettle();
    expect(find.text('帖子被评论'), findsNothing);
    pending.complete();
    await tester.pumpAndSettle();
    expect(find.text('通知回流'), findsNothing);
    expect(repository.markedReadGroupIds, ['201']);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'a late notification receipt cannot replace a later tab selection',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final pending = Completer<void>();
    final repository = _MutableForumNotificationRepository()
      ..notifications = const [_commentNotification]
      ..pendingWrite = pending;
    await _pumpNotificationShell(tester, repository);
    await _openNotificationList(tester);
    await tester.tap(find.text('帖子被评论'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('我的').last);
    await tester.pumpAndSettle();
    pending.complete();
    await tester.pumpAndSettle();
    expect(find.text('已登录用户 user-42'), findsOneWidget);
    expect(find.text('通知回流'), findsNothing);
    expect(repository.markedReadGroupIds, ['201']);
  });

  testWidgets(
      'unavailable notification targets remain in the stale list without opening a post',
      (tester) async {
    final repository = _MutableForumNotificationRepository()
      ..notifications = [
        NotificationListItem.fromJson({
          'voKind': 'PostCommented',
          'voTitle': '原评论已删除',
          'voGroupId': '201',
          'voLatestNotificationId': '301',
          'voIsRead': false,
          'voOccurrenceCount': '1',
          'voUnreadOccurrenceCount': '1',
          'voTarget': {
            'voKind': 'None',
            'voUnavailableReason': 'Notification.Target.Deleted'
          },
          'voExtData': {'app': 'forum', 'postId': '123'},
        }),
      ];
    await _pumpNotificationShell(tester, repository);
    repository.error = const FormatException('旧站点');
    await _openNotificationMenu(tester);
    await tester.tap(find.text('刷新通知'));
    await tester.pumpAndSettle();
    await _openNotificationMenu(tester);
    expect(find.text('通知 1 条（上次）'), findsOneWidget);
    await tester.tap(find.text('查看通知'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('原评论已删除'));
    await tester.pumpAndSettle();
    expect(find.text('只读'), findsOneWidget);
    expect(find.textContaining('查看评论'), findsNothing);
    expect(find.textContaining('查看帖子'), findsNothing);
    expect(find.text('帖子详情'), findsNothing);
    expect(repository.markedReadGroupIds, isEmpty);
  });

  testWidgets('recent browse handoff resumes forum detail from shell chip',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final followUpStore = InMemoryForumFollowUpStore();
    final sessionController = SessionController(
      sessionStore: InMemorySessionStore(),
      refreshService: _FakeSessionRefreshService.missing(),
    );

    await tester.pumpWidget(
      RadishApp(
        environment: const AppEnvironment.development(),
        sessionController: sessionController,
        authController: _buildAuthController(sessionController),
        discoverRepository: _FakeDiscoverRepository(),
        docsRepository: _FakeDocsRepository(),
        forumRepository: _SeededBigIdForumRepository(),
        profileRepository: _FakeProfileRepository(),
        followUpStore: followUpStore,
      ),
    );

    await tester.pump();
    await tester.tap(find.text('论坛'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('查看详情'));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('/forum/post/2042219067430928384'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('radish-recent-action')));
    await tester.pumpAndSettle();
    expect(find.text('继续阅读论坛'), findsOneWidget);
    await tester.tap(find.text('继续阅读论坛'));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('/forum/post/2042219067430928384'), findsOneWidget);
    expect(find.text('继续阅读'), findsWidgets);
  });

  test('recent browse store keeps newest deduplicated targets', () async {
    final followUpStore = InMemoryForumFollowUpStore();

    await followUpStore.writeRecentBrowseHandoff(
      const ForumDetailHandoffTarget(
        postId: 'post-1',
        source: ForumDetailHandoffSource.shell,
        initialTitle: 'First post',
      ),
    );
    await followUpStore.writeRecentBrowseHandoff(
      const ForumDetailHandoffTarget(
        postId: 'post-2',
        source: ForumDetailHandoffSource.publicProfilePost,
        initialTitle: 'Second post',
      ),
    );
    await followUpStore.writeRecentBrowseHandoff(
      const ForumDetailHandoffTarget(
        postId: 'post-1',
        source: ForumDetailHandoffSource.publicProfileComment,
        initialTitle: 'First comment',
        commentId: 'comment-1',
      ),
    );
    await followUpStore.writeRecentBrowseHandoff(
      const ForumDetailHandoffTarget(
        postId: 'post-2',
        source: ForumDetailHandoffSource.discover,
        initialTitle: 'Second post refreshed',
      ),
    );

    final targets = await followUpStore.readRecentBrowseHandoffs();

    expect(targets.map((target) => target.postId), [
      'post-2',
      'post-1',
      'post-1',
    ]);
    expect(targets.first.initialTitle, 'Second post refreshed');
    expect(targets.first.source, ForumDetailHandoffSource.browseHistory);
    expect(targets[1].commentId, 'comment-1');
    expect(await followUpStore.readRecentBrowseHandoff(), targets.first);
  });

  test('recent document store keeps newest deduplicated targets', () async {
    final followUpStore = InMemoryDocsFollowUpStore();

    await followUpStore.writeRecentDocumentTarget(
      const DocsDetailHandoffTarget(
        slug: 'flutter-docs-scope',
        source: DocsDetailHandoffSource.discover,
        initialTitle: 'Flutter docs scope',
      ),
    );
    await followUpStore.writeRecentDocumentTarget(
      const DocsDetailHandoffTarget(
        slug: 'public-docs-reading-boundary',
        source: DocsDetailHandoffSource.docsList,
        initialTitle: 'Public docs reading boundary',
      ),
    );
    await followUpStore.writeRecentDocumentTarget(
      const DocsDetailHandoffTarget(
        slug: 'flutter-docs-scope',
        source: DocsDetailHandoffSource.docsLink,
        initialTitle: 'Flutter docs scope refreshed',
      ),
    );

    final targets = await followUpStore.readRecentDocumentTargets();

    expect(targets.map((target) => target.slug), [
      'flutter-docs-scope',
      'public-docs-reading-boundary',
    ]);
    expect(targets.first.initialTitle, 'Flutter docs scope refreshed');
    expect(targets.first.source, DocsDetailHandoffSource.browseHistory);
    expect(await followUpStore.readRecentDocumentTarget(), targets.first);
  });
}
