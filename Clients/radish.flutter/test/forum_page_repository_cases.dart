part of 'forum_page_test.dart';

void registerForumRepositoryTests() {
  test('http forum repository sends post client submission id', () async {
    final apiClient = _RecordingForumApiClient();
    final repository = HttpForumRepository(
      apiClient: apiClient,
      endpoints: const RadishApiEndpoints(AppEnvironment.development()),
    );

    final postId = await repository.createPost(
      title: 'Flutter 发帖',
      content: '正文',
      categoryId: '9',
      tagNames: const ['flutter', '发布'],
      accessToken: 'access-token',
      clientSubmissionId: 'forum-post:test-key',
    );

    expect(postId, 'created-id');
    expect(apiClient.lastUri?.path, '/api/v1/Post/Publish');
    expect(apiClient.lastBearerToken, 'access-token');
    expect(apiClient.lastBody, {
      'title': 'Flutter 发帖',
      'content': '正文',
      'clientSubmissionId': 'forum-post:test-key',
      'contentType': 'text',
      'categoryId': '9',
      'tagNames': ['flutter', '发布'],
      'isQuestion': false,
    });
  });
  test('http forum repository sends comment client submission id', () async {
    final apiClient = _RecordingForumApiClient();
    final repository = HttpForumRepository(
      apiClient: apiClient,
      endpoints: const RadishApiEndpoints(AppEnvironment.development()),
    );

    final commentId = await repository.createComment(
      postId: 'post-42',
      content: '评论内容',
      accessToken: 'access-token',
      clientSubmissionId: 'forum-comment:test-key',
      parentId: 'comment-1',
      replyToCommentId: 'reply-1',
      replyToCommentSnapshot: '被回复内容',
      replyToUserName: 'radish',
    );

    expect(commentId, 'created-id');
    expect(apiClient.lastUri?.path, '/api/v1/Comment/Create');
    expect(apiClient.lastBearerToken, 'access-token');
    expect(apiClient.lastBody, {
      'postId': 'post-42',
      'content': '评论内容',
      'clientSubmissionId': 'forum-comment:test-key',
      'parentId': 'comment-1',
      'replyToCommentId': 'reply-1',
      'replyToCommentSnapshot': '被回复内容',
      'replyToUserName': 'radish',
    });
  });
  test('answer sends postIdentifier and reads a single answer mutation',
      () async {
    final apiClient = _RecordingForumApiClient();
    final repository = HttpForumRepository(
      apiClient: apiClient,
      endpoints: const RadishApiEndpoints(AppEnvironment.development()),
    );

    final mutation = await repository.answerQuestion(
      postIdentifier: ' pst_question_42 ',
      content: '回答内容',
      accessToken: 'access-token',
      clientSubmissionId: 'forum-answer:test-key',
    );

    expect(mutation.postPublicId, 'pst_question_42');
    expect(mutation.answerCount, 12);
    expect(mutation.answer.id, '9223372036854775804');
    expect(mutation.answer.postId, '9223372036854775805');
    expect(mutation.answer.authorId, '9223372036854775806');
    expect(mutation.answer.content, '回答内容');
    expect(apiClient.lastUri?.path, '/api/v1/Question/Answer');
    expect(apiClient.lastBearerToken, 'access-token');
    expect(apiClient.lastBody, {
      'postIdentifier': 'pst_question_42',
      'content': '回答内容',
      'clientSubmissionId': 'forum-answer:test-key',
    });
  });
  test('blank answer post identifier never reaches the API', () {
    final apiClient = _RecordingForumApiClient();
    final repository = HttpForumRepository(
      apiClient: apiClient,
      endpoints: const RadishApiEndpoints(AppEnvironment.development()),
    );
    expect(
      () => repository.answerQuestion(
        postIdentifier: '   ',
        content: '回答内容',
        accessToken: 'access-token',
        clientSubmissionId: 'forum-answer:test-key',
      ),
      throwsA(isA<RadishApiClientException>().having(
        (error) => error.message,
        'message',
        '回答请求缺少帖子标识',
      )),
    );
    expect(apiClient.lastUri, isNull);
  });
  test('answer mutation rejects detail snapshots and invalid receipts', () {
    const answer = {
      'voAnswerId': '12',
      'voPostId': '42',
      'voAuthorId': '7',
      'voContent': '回答',
    };
    const receipt = <String, Object?>{
      'voPostPublicId': 'pst_question_42',
      'voAnswer': answer,
      'voAnswerCount': 1,
    };
    for (final invalid in [
      {
        'voPostId': '42',
        'voAnswers': [answer],
        'voAnswerCount': 1
      },
      {...receipt, 'voPostPublicId': null},
      {...receipt, 'voAnswerCount': 0},
      {...receipt, 'voAnswerCount': 1.5},
      {...receipt, 'voAnswer': null},
      {
        ...receipt,
        'voAnswer': {...answer, 'voAnswerId': false}
      },
      {
        ...receipt,
        'voAnswer': {...answer, 'voContent': ' '}
      },
      {
        ...receipt,
        'voAnswer': {...answer, 'voAnswerId': ''}
      },
      {
        ...receipt,
        'voAnswer': {...answer, 'voPostId': null}
      },
      {
        ...receipt,
        'voAnswer': {...answer, 'voAuthorId': ' '}
      },
    ]) {
      expect(
          () => ForumAnswerMutation.fromJson(invalid), throwsFormatException);
    }
  });
  test('http forum repository sends post edit client submission id', () async {
    final apiClient = _RecordingForumApiClient();
    final repository = HttpForumRepository(
      apiClient: apiClient,
      endpoints: const RadishApiEndpoints(AppEnvironment.development()),
    );

    final result = await repository.updatePost(
      postId: 'post-42',
      title: '原帖子标题',
      content: '编辑后的正文',
      categoryId: '9',
      tagNames: const ['flutter', '编辑'],
      expectedContentRevision: 3,
      accessToken: 'access-token',
      clientSubmissionId: 'forum-post-edit:test-key',
    );

    expect(apiClient.lastUri?.path, '/api/v1/Post/Update');
    expect(apiClient.lastBearerToken, 'access-token');
    expect(apiClient.lastBody, {
      'postId': 'post-42',
      'title': '原帖子标题',
      'content': '编辑后的正文',
      'categoryId': '9',
      'tagNames': ['flutter', '编辑'],
      'expectedContentRevision': 3,
      'clientSubmissionId': 'forum-post-edit:test-key',
    });
    expect(result.contentRevision, 4);
  });
  test('http forum repository sends comment edit client submission id',
      () async {
    final apiClient = _RecordingForumApiClient();
    final repository = HttpForumRepository(
      apiClient: apiClient,
      endpoints: const RadishApiEndpoints(AppEnvironment.development()),
    );

    final result = await repository.updateComment(
      commentId: 'comment-42',
      content: '编辑后的评论',
      expectedContentRevision: 5,
      accessToken: 'access-token',
      clientSubmissionId: 'forum-comment-edit:test-key',
    );

    expect(apiClient.lastUri?.path, '/api/v1/Comment/Update');
    expect(apiClient.lastBearerToken, 'access-token');
    expect(apiClient.lastBody, {
      'commentId': 'comment-42',
      'content': '编辑后的评论',
      'expectedContentRevision': 5,
      'clientSubmissionId': 'forum-comment-edit:test-key',
    });
    expect(result.contentRevision, 6);
  });
  test('http forum repository rejects blank client submission id', () async {
    final repository = HttpForumRepository(
      apiClient: _RecordingForumApiClient(),
      endpoints: const RadishApiEndpoints(AppEnvironment.development()),
    );

    expect(
      () => repository.createPost(
        title: 'Flutter 发帖',
        content: '正文',
        categoryId: '9',
        tagNames: const ['flutter'],
        accessToken: 'access-token',
        clientSubmissionId: ' ',
      ),
      throwsA(
        isA<RadishApiClientException>().having(
          (error) => error.message,
          'message',
          '发帖请求缺少提交意图 ID',
        ),
      ),
    );

    expect(
      () => repository.createComment(
        postId: 'post-42',
        content: '评论内容',
        accessToken: 'access-token',
        clientSubmissionId: ' ',
      ),
      throwsA(
        isA<RadishApiClientException>().having(
          (error) => error.message,
          'message',
          '评论请求缺少提交意图 ID',
        ),
      ),
    );

    expect(
      () => repository.answerQuestion(
        postIdentifier: 'post-42',
        content: '回答内容',
        accessToken: 'access-token',
        clientSubmissionId: ' ',
      ),
      throwsA(
        isA<RadishApiClientException>().having(
          (error) => error.message,
          'message',
          '回答请求缺少提交意图 ID',
        ),
      ),
    );

    expect(
      () => repository.updatePost(
        postId: 'post-42',
        title: 'Flutter 发帖',
        content: '正文',
        categoryId: '9',
        tagNames: const ['flutter'],
        expectedContentRevision: 1,
        accessToken: 'access-token',
        clientSubmissionId: ' ',
      ),
      throwsA(
        isA<RadishApiClientException>().having(
          (error) => error.message,
          'message',
          '帖子编辑请求缺少提交意图 ID',
        ),
      ),
    );

    expect(
      () => repository.updateComment(
        commentId: 'comment-42',
        content: '评论内容',
        expectedContentRevision: 1,
        accessToken: 'access-token',
        clientSubmissionId: ' ',
      ),
      throwsA(
        isA<RadishApiClientException>().having(
          (error) => error.message,
          'message',
          '评论编辑请求缺少提交意图 ID',
        ),
      ),
    );
  });

  test('http forum repository keeps Post/GetList target mapping and long ids',
      () async {
    final apiClient = _RecordingForumApiClient();
    final repository = HttpForumRepository(
      apiClient: apiClient,
      endpoints: const RadishApiEndpoints(AppEnvironment.development()),
    );

    final page = await repository.getPostPage(
      pageIndex: 2,
      pageSize: 20,
      sort: ForumFeedSort.hottest,
    );

    expect(apiClient.lastUri?.path, '/api/v1/Post/GetList');
    expect(apiClient.lastUri?.queryParameters['pageIndex'], '2');
    expect(apiClient.lastUri?.queryParameters['pageSize'], '20');
    expect(apiClient.lastUri?.queryParameters['sortBy'], 'hottest');
    expect(apiClient.lastUri?.queryParameters['postType'], 'all');
    expect(page.posts.single.id, '9223372036854775806');
    expect(page.posts.single.categoryId, '9223372036854775805');
    expect(page.posts.single.authorId, '9223372036854775804');
  });
}
