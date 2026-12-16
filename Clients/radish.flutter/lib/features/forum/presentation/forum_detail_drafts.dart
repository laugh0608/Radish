part of 'forum_detail_page.dart';

typedef _ForumDraftOwner = ({
  int? epoch,
  String? userId,
  ServerIdentity? instance,
});

/// 只属于当前详情页。评论和回复共用输入框，编辑时保留开始编辑的版本。
class _ForumDetailDrafts extends PopEntry<void> {
  _ForumDetailDrafts() {
    _inputs.addListener(_updateCanPop);
  }

  ModalRoute<dynamic>? _route;
  bool _confirming = false;
  bool _submitting = false;

  @override
  final ValueNotifier<bool> canPopNotifier = ValueNotifier(true);

  final comment = TextEditingController();
  final quickReply = TextEditingController();
  final answer = TextEditingController();
  final postEdit = TextEditingController();
  final commentEdit = TextEditingController();
  ForumPostDetail? editingPost;
  _ForumCommentEditTarget? editingComment;

  late final _inputs = Listenable.merge([
    comment,
    quickReply,
    answer,
    postEdit,
    commentEdit,
  ]);

  bool get hasChanges =>
      comment.text.trim().isNotEmpty ||
      quickReply.text.trim().isNotEmpty ||
      answer.text.trim().isNotEmpty ||
      (editingPost != null && postEdit.text != editingPost!.content) ||
      (editingComment != null &&
          commentEdit.text != editingComment!.initialContent);

  void editPost(ForumPostDetail? post) {
    editingPost = post;
    postEdit.text = post?.content ?? '';
  }

  void editComment(_ForumCommentEditTarget? target) {
    editingComment = target;
    commentEdit.text = target?.initialContent ?? '';
  }

  // 与输入同步更新，防止首个字符和返回发生在同一帧时使用上一帧的判断。
  void _updateCanPop() {
    canPopNotifier.value = !_submitting && !hasChanges;
  }

  set isSubmitting(bool value) {
    _submitting = value;
    _updateCanPop();
  }

  void attach(ModalRoute<dynamic>? route) {
    if (_route == route) return;
    _route?.unregisterPopEntry(this);
    _route = route;
    route?.registerPopEntry(this);
  }

  void dispose() {
    attach(null);
    canPopNotifier.dispose();
    comment.dispose();
    quickReply.dispose();
    answer.dispose();
    postEdit.dispose();
    commentEdit.dispose();
  }

  @override
  Future<void> onPopInvokedWithResult(bool didPop, void result) async {
    final route = _route;
    final context = route?.subtreeContext;
    if (didPop ||
        _confirming ||
        _submitting ||
        !hasChanges ||
        route == null ||
        !route.isCurrent ||
        context == null) {
      return;
    }
    _confirming = true;
    try {
      final discard = await showDialog<bool>(
        context: context,
        useRootNavigator: false,
        builder: (context) => AlertDialog(
          scrollable: true,
          title: const Text('放弃未提交的内容？'),
          content: const Text('离开后，本页未发布的内容和未保存的修改都会丢失。'),
          actions: [
            TextButton(
              autofocus: true,
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('继续编辑'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('放弃并离开'),
            ),
          ],
        ),
      );
      if (discard == true &&
          route == _route &&
          route.isCurrent &&
          !_submitting) {
        route.navigator?.pop();
      }
    } finally {
      _confirming = false;
    }
  }
}
