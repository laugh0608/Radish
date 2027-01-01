import 'package:flutter/foundation.dart';

import '../../../core/network/radish_api_client.dart';
import '../data/forum_models.dart';
import '../data/forum_repository.dart';

enum ForumDetailStatus {
  idle,
  loading,
  ready,
  error,
}

class ForumDetailState {
  const ForumDetailState({
    required this.status,
    this.postId,
    this.detail,
    this.errorMessage,
  });

  const ForumDetailState.idle()
      : this(
          status: ForumDetailStatus.idle,
        );

  final ForumDetailStatus status;
  final String? postId;
  final ForumPostDetail? detail;
  final String? errorMessage;

  bool get isIdle => status == ForumDetailStatus.idle;

  bool get isLoading => status == ForumDetailStatus.loading;

  bool get isReady => status == ForumDetailStatus.ready;

  bool get isError => status == ForumDetailStatus.error;

  ForumDetailState copyWith({
    ForumDetailStatus? status,
    String? postId,
    bool clearPostId = false,
    ForumPostDetail? detail,
    bool clearDetail = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ForumDetailState(
      status: status ?? this.status,
      postId: clearPostId ? null : (postId ?? this.postId),
      detail: clearDetail ? null : (detail ?? this.detail),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class ForumDetailController extends ChangeNotifier {
  ForumDetailController({
    required ForumRepository repository,
  }) : _repository = repository;

  final ForumRepository _repository;
  ForumDetailState _state = const ForumDetailState.idle();
  int _requestVersion = 0;

  ForumDetailState get state => _state;

  @override
  void dispose() {
    _requestVersion++;
    super.dispose();
  }

  Future<void> openPost(String postId) async {
    final normalizedPostId = postId.trim();
    if (normalizedPostId.isEmpty) {
      return;
    }

    if (_state.postId == normalizedPostId &&
        (_state.isLoading || _state.isReady)) {
      return;
    }

    await _load(normalizedPostId);
  }

  Future<void> refresh() async {
    final postId = _state.postId;
    if (postId == null || postId.isEmpty) {
      return;
    }

    await _load(postId);
  }

  bool applyAnswerMutation(
    ForumAnswerMutation mutation, {
    required String userId,
  }) {
    final detail = _state.detail;
    final question = detail?.question;
    final answer = mutation.answer;
    final publicId = detail?.publicId?.trim() ?? '';
    if (detail == null ||
        !detail.isQuestion ||
        detail.id != answer.postId ||
        (question != null && question.postId != detail.id) ||
        (publicId.isNotEmpty && publicId != mutation.postPublicId) ||
        answer.authorId != userId) {
      return false;
    }

    final answers = [...?question?.answers];
    // 重放可能晚于详情刷新，已在列表中的回答保留其当前内容和采纳状态。
    final existing = answers.indexWhere((item) => item.id == answer.id);
    if (existing < 0) {
      // 详情使用 answerSort=default，采纳置顶，其余按创建时间升序。
      answers.add(answer);
    } else if (answers[existing].authorId != userId) {
      return false;
    }

    // 提交前开始的刷新不能再用旧快照覆盖这次写入。
    _requestVersion++;
    _state = _state.copyWith(
      status: ForumDetailStatus.ready,
      detail: detail.withQuestion(ForumQuestionDetail(
        postId: detail.id,
        isSolved: question?.isSolved ?? detail.isSolved,
        acceptedAnswerId: question?.acceptedAnswerId,
        answerCount: mutation.answerCount,
        answers: answers,
      )),
      clearError: true,
    );
    notifyListeners();
    return true;
  }

  void applyPostEdit({
    required String postId,
    required String title,
    required String content,
    required int contentRevision,
  }) {
    final detail = _state.detail;
    if (detail == null || detail.id.trim() != postId.trim()) {
      return;
    }

    _state = _state.copyWith(
      status: ForumDetailStatus.ready,
      detail: detail.copyWith(
        title: title,
        content: content,
        contentRevision: contentRevision,
        updateTime: DateTime.now().toUtc().toIso8601String(),
      ),
      clearError: true,
    );
    notifyListeners();
  }

  Future<void> _load(String postId) async {
    final requestVersion = ++_requestVersion;
    _state = _state.copyWith(
      status: ForumDetailStatus.loading,
      postId: postId,
      clearError: true,
    );
    notifyListeners();

    try {
      final detail = await _repository.getPostDetail(postId: postId);

      if (requestVersion != _requestVersion) {
        return;
      }

      _state = _state.copyWith(
        status: ForumDetailStatus.ready,
        postId: postId,
        detail: detail,
        clearError: true,
      );
      notifyListeners();
    } on RadishApiClientException catch (error) {
      _setError(requestVersion, postId, error.message);
    } on FormatException catch (error) {
      _setError(
        requestVersion,
        postId,
        '帖子详情返回格式异常：${error.message}',
      );
    }
  }

  void _setError(int requestVersion, String postId, String message) {
    if (requestVersion != _requestVersion) {
      return;
    }

    _state = _state.copyWith(
      status: ForumDetailStatus.error,
      postId: postId,
      errorMessage: message,
    );
    notifyListeners();
  }
}
