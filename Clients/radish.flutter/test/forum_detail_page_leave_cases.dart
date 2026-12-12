part of 'forum_detail_page_test.dart';

class _PendingPostEditRepository extends _RecordingForumEditRepository {
  final result = Completer<ForumContentEditResult>();

  @override
  Future<ForumContentEditResult> updatePost({
    required String postId,
    required String title,
    required String content,
    required String categoryId,
    required List<String> tagNames,
    required int expectedContentRevision,
    required String accessToken,
    required String clientSubmissionId,
  }) =>
      result.future;
}

class _DelayedDetailReads extends _PagedForumRepository {
  final finish = Completer<void>();
  bool hasOpened = false;

  @override
  Future<ForumPostDetail> getPostDetail({required String postId}) async {
    if (hasOpened) await finish.future;
    hasOpened = true;
    return super.getPostDetail(postId: postId);
  }

  @override
  Future<ForumCommentPage> getRootCommentsPage({
    required String postId,
    required int pageIndex,
    required int pageSize,
    String sortBy = 'default',
  }) async {
    if (pageIndex > 1) await finish.future;
    return super.getRootCommentsPage(
        postId: postId,
        pageIndex: pageIndex,
        pageSize: pageSize,
        sortBy: sortBy);
  }

  @override
  Future<ForumChildCommentPage> getChildCommentsPage({
    required String parentId,
    required int pageIndex,
    required int pageSize,
  }) async {
    await finish.future;
    return super.getChildCommentsPage(
        parentId: parentId, pageIndex: pageIndex, pageSize: pageSize);
  }
}

class _DetailTokenRefresh extends SessionRefreshService {
  const _DetailTokenRefresh()
      : super(environment: const AppEnvironment.development());

  @override
  Future<AuthSession> refresh(AuthSession session) async =>
      session.copyWith(accessToken: 'refreshed-token');
}

class _PendingQuickReplyRepository extends _PagedForumRepository {
  final result = Completer<ForumQuickReplySummary>();

  @override
  Future<ForumQuickReplySummary> createQuickReply({
    required String postId,
    required String content,
    required String accessToken,
  }) =>
      result.future;
}

class _PendingAnswerRepository extends _RecordingAnswerForumRepository {
  final release = Completer<void>();

  @override
  Future<ForumAnswerMutation> answerQuestion({
    required String postIdentifier,
    required String content,
    required String accessToken,
    required String clientSubmissionId,
  }) async {
    final receipt = await super.answerQuestion(
      postIdentifier: postIdentifier,
      content: content,
      accessToken: accessToken,
      clientSubmissionId: clientSubmissionId,
    );
    await release.future;
    return receipt;
  }
}

class _PendingCommentRepository extends _PagedForumRepository {
  final result = Completer<String>();

  @override
  Future<String> createComment({
    required String postId,
    required String content,
    required String accessToken,
    required String clientSubmissionId,
    String? parentId,
    String? replyToCommentId,
    String? replyToCommentSnapshot,
    String? replyToUserName,
  }) =>
      result.future;
}

AuthSession _detailSession(String userId) => AuthSession(
      accessToken: 'access-token',
      refreshToken: 'refresh-token',
      userId: userId,
      expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
    );

Future<SessionController> _createDetailSession(String userId) async {
  final session = SessionController(
    sessionStore: InMemorySessionStore(),
    refreshService: const _DetailTokenRefresh(),
  );
  addTearDown(session.dispose);
  await session.setSession(_detailSession(userId));
  return session;
}

Future<SessionController> _openDetailRoute(
  WidgetTester tester, {
  required ForumRepository repository,
  String userId = 'user-current',
  Size size = const Size(1200, 2200),
}) async {
  await _setForumViewport(tester, size);
  final session = await _createDetailSession(userId);
  await tester.pumpWidget(
    _forumTestApp(home: const Scaffold(body: Text('帖子列表'))),
  );
  await _pushDetail(tester, repository, session);
  return session;
}

Future<void> _pushDetail(
  WidgetTester tester,
  ForumRepository repository,
  SessionController session,
) async {
  final navigator = tester.state<NavigatorState>(find.byType(Navigator));
  unawaited(navigator.push<void>(MaterialPageRoute<void>(
    builder: (_) => ForumDetailPage(
      environment: const AppEnvironment.development(),
      repository: repository,
      postId: 'post-42',
      sessionController: session,
    ),
  )));
  await tester.pumpAndSettle();
}

Future<void> _tapDetailControl(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _requestDetailBack(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

String _inputText(WidgetTester tester, Finder finder) =>
    tester.widget<TextField>(finder).controller!.text;

void runForumDetailLeaveCases() {
  group('detail leave', () {
    testWidgets('app bar keeps a root comment until discard is explicit',
        (tester) async {
      final repository = _RecordingCommentForumRepository();
      final session = await _openDetailRoute(tester, repository: repository);
      await tester.enterText(_commentTextField(), '一条未发布的评论');
      await tester.pump();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
      await _tapDetailControl(tester, find.text('继续编辑'));
      expect(_inputText(tester, _commentTextField()), '一条未发布的评论');
      await _requestDetailBack(tester);
      await _tapDetailControl(tester, find.text('放弃并离开'));
      expect(find.text('帖子列表'), findsOneWidget);
      expect(repository.createCommentRequests, isEmpty);
      await _pushDetail(tester, repository, session);
      expect(_inputText(tester, _commentTextField()), isEmpty);
      await _requestDetailBack(tester);
      expect(find.text('帖子列表'), findsOneWidget);
    },
        variant: const TargetPlatformVariant({
          TargetPlatform.macOS,
          TargetPlatform.android,
          TargetPlatform.iOS,
        }));

    testWidgets(
        'system back keeps reply context and a successful reply releases it',
        (tester) async {
      final repository = _RecordingCommentForumRepository();
      await _openDetailRoute(tester, repository: repository);
      await _tapDetailControl(tester, find.text('回复评论').first);
      final field = _commentTextField(hintText: '写下你的回复...');
      await tester.enterText(field, '稍后发布的回复');
      await tester.pump();
      await _requestDetailBack(tester);
      expect(find.byType(AlertDialog), findsOneWidget);
      await _requestDetailBack(tester);
      expect(find.text('回复 @radish'), findsOneWidget);
      expect(_inputText(tester, field), '稍后发布的回复');
      await _tapDetailControl(tester, find.text('发布回复'));
      expect(repository.createCommentRequests.single.replyToCommentId,
          'comment-1');
      await _requestDetailBack(tester);
      expect(find.text('帖子列表'), findsOneWidget);
    });

    testWidgets('empty and whitespace-only inputs never block leaving',
        (tester) async {
      await _openDetailRoute(tester,
          repository: _QuestionAnswerForumRepository());
      await tester.enterText(_answerTextField(), '  ');
      await tester.enterText(_quickReplyTextField(), '  ');
      await tester.enterText(_commentTextField(), '已删除');
      await tester.enterText(_commentTextField(), '');
      await tester.pump();
      await _requestDetailBack(tester);
      expect(find.text('帖子列表'), findsOneWidget);
    });

    testWidgets('answer and quick reply are protected independently',
        (tester) async {
      await _openDetailRoute(tester,
          repository: _RecordingAnswerForumRepository(),
          size: const Size(390, 844));
      await tester.enterText(_answerTextField(), '我的回答');
      await tester.pump();
      await _requestDetailBack(tester);
      await _tapDetailControl(tester, find.text('继续编辑'));
      await tester.enterText(_quickReplyTextField(), '一起加油');
      await tester.pump();
      await _tapDetailControl(tester, find.text('发布回答'));
      expect(_inputText(tester, _answerTextField()), isEmpty);
      await _requestDetailBack(tester);
      await _tapDetailControl(tester, find.text('继续编辑'));
      expect(_inputText(tester, _quickReplyTextField()), '一起加油');
      await _tapDetailControl(tester, find.text('发布轻回应'));
      await _requestDetailBack(tester);
      expect(find.text('帖子列表'), findsOneWidget);
    });

    testWidgets('editing a post compares with the original even when cleared',
        (tester) async {
      await _openDetailRoute(tester,
          repository: _RecordingForumEditRepository(), userId: 'user-9');
      await _tapDetailControl(tester, find.text('编辑正文'));
      final original = _inputText(tester, _postEditTextField());
      await tester.enterText(_postEditTextField(), '');
      await tester.pump();
      await _requestDetailBack(tester);
      await _tapDetailControl(tester, find.text('继续编辑'));
      expect(_inputText(tester, _postEditTextField()), isEmpty);
      await tester.enterText(_postEditTextField(), original);
      await tester.pump();
      await _requestDetailBack(tester);
      expect(find.text('帖子列表'), findsOneWidget);
    });

    testWidgets('an untouched comment edit does not block leaving',
        (tester) async {
      await _openDetailRoute(tester,
          repository: _RecordingForumEditRepository(), userId: 'user-1');
      await _tapDetailControl(tester, find.text('编辑评论'));
      expect(_inputText(tester, _commentEditTextField()), 'Root comment one');
      await _requestDetailBack(tester);
      expect(find.text('帖子列表'), findsOneWidget);
    });

    testWidgets('failed comment edit keeps its original, text and retry key',
        (tester) async {
      final repository = _CommentEditFailingForumRepository();
      await _openDetailRoute(tester, repository: repository, userId: 'user-1');
      await _tapDetailControl(tester, find.text('编辑评论'));
      await tester.enterText(_commentEditTextField(), '需要重试的内容');
      await tester.pump();
      await _tapDetailControl(tester, find.text('保存评论'));
      await _requestDetailBack(tester);
      await _tapDetailControl(tester, find.text('继续编辑'));
      expect(_inputText(tester, _commentEditTextField()), '需要重试的内容');
      await _tapDetailControl(tester, find.text('重试保存'));
      expect(repository.updateCommentRequests, hasLength(2));
      expect(repository.updateCommentRequests.last.clientSubmissionId,
          repository.updateCommentRequests.first.clientSubmissionId);
      await tester.enterText(_commentEditTextField(), 'Root comment one');
      await tester.pump();
      await _requestDetailBack(tester);
      expect(find.text('帖子列表'), findsOneWidget);
    });

    testWidgets('pending write blocks back and failure restores confirmation',
        (tester) async {
      final repository = _PendingCommentRepository();
      await _openDetailRoute(tester, repository: repository);
      await tester.enterText(_commentTextField(), '发布中的评论');
      await tester.pump();
      await _tapDetailControl(tester, find.text('发布评论'));
      expect(find.text('正在发布'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await _requestDetailBack(tester);
      expect(find.byType(ForumDetailPage), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      repository.result.completeError(const RadishApiClientException('评论发送失败'));
      await tester.pumpAndSettle();
      await _requestDetailBack(tester);
      await _tapDetailControl(tester, find.text('继续编辑'));
      expect(_inputText(tester, _commentTextField()), '发布中的评论');
      expect(find.text('评论发送失败'), findsOneWidget);
    });

    testWidgets(
        'refreshing credentials preserves drafts, changing accounts clears them',
        (tester) async {
      final session = await _openDetailRoute(tester,
          repository: _RecordingForumEditRepository(), userId: 'user-1');
      await _tapDetailControl(tester, find.text('编辑评论'));
      await tester.enterText(_commentEditTextField(), '原账户的修改');
      await tester.enterText(_commentTextField(), '原账户的评论');
      await tester.enterText(_quickReplyTextField(), '原账户的轻回应');
      await tester.pump();
      expect(await session.resolveAccessToken(forceRefresh: true),
          'refreshed-token');
      await tester.pumpAndSettle();
      expect(_inputText(tester, _commentEditTextField()), '原账户的修改');
      expect(_inputText(tester, _commentTextField()), '原账户的评论');
      expect(_inputText(tester, _quickReplyTextField()), '原账户的轻回应');

      await session.setSession(_detailSession('user-2'));
      await tester.pumpAndSettle();
      expect(_commentEditTextField(), findsNothing);
      expect(_inputText(tester, _commentTextField()), isEmpty);
      expect(_inputText(tester, _quickReplyTextField()), isEmpty);
      await _requestDetailBack(tester);
      expect(find.text('帖子列表'), findsOneWidget);
    });

    testWidgets('old confirmation cannot close a new session', (tester) async {
      final session =
          await _openDetailRoute(tester, repository: _PagedForumRepository());
      await _tapDetailControl(tester, find.text('回复评论').first);
      await tester.enterText(
          _commentTextField(hintText: '写下你的回复...'), '退出前的回复');
      await tester.pump();
      await _requestDetailBack(tester);
      await session.clearSession();
      await session.setSession(_detailSession('user-current'));
      await tester.pumpAndSettle();
      await _tapDetailControl(tester, find.text('放弃并离开'));
      expect(find.byType(ForumDetailPage), findsOneWidget);
      expect(find.text('回复 @radish'), findsNothing);
      expect(_inputText(tester, _commentTextField()), isEmpty);
      await _requestDetailBack(tester);
      expect(find.text('帖子列表'), findsOneWidget);
    });

    testWidgets('late successful comment cannot clear a new account input',
        (tester) async {
      final repository = _PendingCommentRepository();
      final session = await _openDetailRoute(tester, repository: repository);
      await tester.enterText(_commentTextField(), '旧账户的评论');
      await tester.pump();
      await _tapDetailControl(tester, find.text('发布评论'));
      await session.setSession(_detailSession('user-2'));
      await tester.pumpAndSettle();
      expect(_inputText(tester, _commentTextField()), isEmpty);
      await tester.enterText(_commentTextField(), '新账户的评论');
      repository.result.complete('id-from-previous-session');
      await tester.pumpAndSettle();
      expect(find.text('旧账户的评论'), findsNothing);
      expect(find.text('评论已发布，已显示在评论区顶部。'), findsNothing);
      expect(_inputText(tester, _commentTextField()), '新账户的评论');
      await _requestDetailBack(tester);
      expect(find.byType(AlertDialog), findsOneWidget);
    });

    testWidgets(
        'pending answer blocks back and cannot affect a new login of the same user',
        (tester) async {
      final repository = _PendingAnswerRepository();
      final session = await _openDetailRoute(tester, repository: repository);
      await tester.enterText(_answerTextField(), '上次登录的回答');
      await tester.pump();
      final button = find.text('发布回答');
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pump();
      expect(repository.answerRequests, hasLength(1));
      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(ForumDetailPage), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);

      await session.clearSession();
      await session.setSession(_detailSession('user-current'));
      await tester.pumpAndSettle();
      expect(_inputText(tester, _answerTextField()), isEmpty);
      await tester.enterText(_answerTextField(), '重新登录后的回答');
      repository.release.complete();
      await tester.pumpAndSettle();
      expect(find.text('上次登录的回答'), findsNothing);
      expect(find.text('回答已发布，已显示在回答区。'), findsNothing);
      expect(find.text('2 个回答'), findsWidgets);
      expect(find.text('已采纳'), findsOneWidget);
      expect(repository.answerRequests, hasLength(1));
      await _requestDetailBack(tester);
      await _tapDetailControl(tester, find.text('继续编辑'));
      expect(_inputText(tester, _answerTextField()), '重新登录后的回答');
    });

    testWidgets(
        'pending quick reply blocks back and its error belongs to the original session',
        (tester) async {
      final repository = _PendingQuickReplyRepository();
      final session = await _openDetailRoute(tester, repository: repository);
      await tester.enterText(_quickReplyTextField(), '旧账户的轻回应');
      await tester.pump();
      final button = find.text('发布轻回应');
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pump();
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('正在发布...'), findsOneWidget);
      await session.setSession(_detailSession('user-2'));
      await tester.pumpAndSettle();
      repository.result
          .completeError(const RadishApiClientException('上一次提交失败'));
      await tester.pumpAndSettle();
      expect(find.text('上一次提交失败'), findsNothing);
      expect(_inputText(tester, _quickReplyTextField()), isEmpty);
      await _requestDetailBack(tester);
      expect(find.text('帖子列表'), findsOneWidget);
    });

    testWidgets(
        'changing post or repository clears drafts even for matching ids',
        (tester) async {
      await _setForumViewport(tester, const Size(1200, 2200));
      final session = await _createDetailSession('user-current');
      Future<void> showPost(ForumRepository repository, String postId) async {
        await tester.pumpWidget(_forumTestApp(
          home: ForumDetailPage(
            environment: const AppEnvironment.development(),
            repository: repository,
            postId: postId,
            sessionController: session,
          ),
        ));
        await tester.pumpAndSettle();
      }

      final firstServer = _PagedForumRepository();
      await showPost(firstServer, 'post-42');
      await tester.enterText(_commentTextField(), '第一帖的评论');
      await showPost(firstServer, 'post-43');
      expect(_inputText(tester, _commentTextField()), isEmpty);
      await tester.enterText(_commentTextField(), '第二帖的评论');
      await showPost(_PagedForumRepository(), 'post-43');
      expect(_inputText(tester, _commentTextField()), isEmpty);
    });

    testWidgets('resizing and refreshing keep in-progress edits and reply text',
        (tester) async {
      await _openDetailRoute(tester,
          repository: _RecordingForumEditRepository(),
          userId: 'user-9',
          size: const Size(1440, 1800));
      await _tapDetailControl(tester, find.text('编辑正文'));
      await tester.enterText(_postEditTextField(), '窗口缩小前的修改');
      await _tapDetailControl(tester, find.text('回复评论').first);
      await tester.enterText(
          _commentTextField(hintText: '写下你的回复...'), '窗口缩小前的回复');
      await tester.pump();
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpAndSettle();
      await _tapDetailControl(tester, find.text('刷新详情'));
      await _requestDetailBack(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(_inputText(tester, _postEditTextField()), '窗口缩小前的修改');
      expect(find.text('回复 @radish'), findsOneWidget);
      expect(_inputText(tester, _commentTextField(hintText: '写下你的回复...')),
          '窗口缩小前的回复');
    });

    testWidgets(
        'discard during refresh ignores reads finishing after the route is gone',
        (tester) async {
      final repository = _DelayedDetailReads();
      await _openDetailRoute(tester, repository: repository);
      await tester.enterText(_commentTextField(), '返回前的评论');
      await tester.pump();
      await _tapDetailControl(tester, find.text('查看回复').first);
      expect(find.text('正在加载回复...'), findsOneWidget);
      final more = find.text('加载更多评论');
      await tester.ensureVisible(more);
      await tester.tap(more);
      await tester.pump();
      expect(find.text('正在加载更多评论...'), findsOneWidget);
      await tester.tap(find.text('刷新详情'));
      await tester.pump();
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('放弃并离开'));
      await tester.pumpAndSettle();
      expect(find.text('帖子列表'), findsOneWidget);
      repository.finish.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'even an unchanged edit cannot leave during save; success releases back',
        (tester) async {
      final repository = _PendingPostEditRepository();
      await _openDetailRoute(tester, repository: repository, userId: 'user-9');
      await _tapDetailControl(tester, find.text('编辑正文'));
      await tester.ensureVisible(find.text('保存正文'));
      await tester.tap(find.text('保存正文'));
      await _requestDetailBack(tester);
      expect(find.text('正在保存'), findsOneWidget);
      expect(find.byType(ForumDetailPage), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      repository.result
          .complete(const ForumContentEditResult(contentRevision: 2));
      await tester.pumpAndSettle();
      expect(_postEditTextField(), findsNothing);
      await _requestDetailBack(tester);
      expect(find.text('帖子列表'), findsOneWidget);
    });

    testWidgets('cancel after a failed post edit releases its changes',
        (tester) async {
      await _openDetailRoute(tester,
          repository: _PostEditFailingForumRepository(), userId: 'user-9');
      await _tapDetailControl(tester, find.text('编辑正文'));
      await tester.enterText(_postEditTextField(), '保存失败的正文');
      await tester.pump();
      await _tapDetailControl(tester, find.text('保存正文'));
      await _requestDetailBack(tester);
      await _tapDetailControl(tester, find.text('继续编辑'));
      expect(_inputText(tester, _postEditTextField()), '保存失败的正文');
      await _tapDetailControl(tester, find.text('取消编辑'));
      await _requestDetailBack(tester);
      expect(find.text('帖子列表'), findsOneWidget);
    });

    testWidgets(
        'a saved edit no longer blocks leaving after another input is cleared',
        (tester) async {
      await _openDetailRoute(tester,
          repository: _RecordingForumEditRepository(), userId: 'user-1');
      await _tapDetailControl(tester, find.text('编辑评论'));
      await tester.enterText(_commentEditTextField(), '修改后的根评论');
      await tester.enterText(_quickReplyTextField(), '单独保留的轻回应');
      await tester.pump();
      await _tapDetailControl(tester, find.text('保存评论'));
      expect(_commentEditTextField(), findsNothing);
      await _requestDetailBack(tester);
      await _tapDetailControl(tester, find.text('继续编辑'));
      expect(_inputText(tester, _quickReplyTextField()), '单独保留的轻回应');
      await tester.enterText(_quickReplyTextField(), '');
      await tester.pump();
      await _requestDetailBack(tester);
      expect(find.text('帖子列表'), findsOneWidget);
    });

    testWidgets(
        'back immediately after the first keystroke keeps the new input',
        (tester) async {
      await _openDetailRoute(tester, repository: _PagedForumRepository());
      await tester.enterText(_commentTextField(), '字');
      await _requestDetailBack(tester);
      expect(find.byType(AlertDialog), findsOneWidget);
      await _tapDetailControl(tester, find.text('继续编辑'));
      expect(_inputText(tester, _commentTextField()), '字');
    });

    testWidgets(
        'finishing one of two writes does not unlock the other or lock a new account',
        (tester) async {
      final repository = _PendingCommentRepository();
      final session = await _openDetailRoute(tester, repository: repository);
      await tester.enterText(_commentTextField(), '仍在提交');
      await tester.pump();
      await _tapDetailControl(tester, find.text('发布评论'));
      await tester.enterText(_quickReplyTextField(), '先完成');
      await _tapDetailControl(tester, find.text('发布轻回应'));
      expect(_inputText(tester, _quickReplyTextField()), isEmpty);
      await _requestDetailBack(tester);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('正在发布'), findsOneWidget);

      await session.setSession(_detailSession('user-2'));
      await tester.pumpAndSettle();
      expect(_inputText(tester, _commentTextField()), isEmpty);
      await _requestDetailBack(tester);
      expect(find.text('帖子列表'), findsOneWidget);
      repository.result.complete('old-id');
      await tester.pumpAndSettle();
    });

    testWidgets(
        'iOS edge swipe cannot discard changes and works again when clean',
        (tester) async {
      await _openDetailRoute(tester,
          repository: _PagedForumRepository(), size: const Size(390, 844));
      Future<void> swipeBack() async {
        await tester.flingFrom(
            const Offset(2, 180), const Offset(360, 0), 1200);
        await tester.pumpAndSettle();
      }

      await tester.enterText(_commentTextField(), '滑动前的文字');
      await tester.pumpAndSettle();
      await swipeBack();
      expect(_inputText(tester, _commentTextField()), '滑动前的文字');
      await tester.enterText(_commentTextField(), '');
      await tester.pumpAndSettle();
      await swipeBack();
      expect(find.text('帖子列表'), findsOneWidget);
    }, variant: const TargetPlatformVariant({TargetPlatform.iOS}));
  });
}
