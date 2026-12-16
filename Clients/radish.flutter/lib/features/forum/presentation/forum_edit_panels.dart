import 'package:flutter/material.dart';

class ForumPostEditPanel extends StatelessWidget {
  const ForumPostEditPanel({
    required this.controller,
    required this.isEditing,
    required this.onStart,
    required this.onCancel,
    required this.isSubmitting,
    required this.submitErrorMessage,
    required this.submitSuccessMessage,
    required this.onSubmit,
    super.key,
  });

  final TextEditingController controller;
  final bool isEditing;
  final VoidCallback onStart;
  final VoidCallback onCancel;
  final bool isSubmitting;
  final String? submitErrorMessage;
  final String? submitSuccessMessage;
  final Future<void> Function(String content) onSubmit;

  Future<void> _submit() async {
    final content = controller.text.trim();
    if (content.isEmpty || isSubmitting) {
      return;
    }

    await onSubmit(content);
  }

  @override
  Widget build(BuildContext context) {
    if (!isEditing) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (submitSuccessMessage != null &&
              submitSuccessMessage!.isNotEmpty) ...[
            _ForumEditInlineSuccessCard(
              message: submitSuccessMessage!,
            ),
            const SizedBox(height: 12),
          ],
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: isSubmitting ? null : onStart,
              icon: const Icon(Icons.edit_note_outlined),
              label: const Text('编辑正文'),
            ),
          ),
        ],
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '编辑帖子正文',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            if (submitErrorMessage != null &&
                submitErrorMessage!.isNotEmpty) ...[
              const SizedBox(height: 12),
              _ForumEditInlineErrorCard(
                title: '帖子编辑失败',
                message: submitErrorMessage!,
                retryLabel: '重试保存',
                onRetry: _submit,
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              minLines: 5,
              maxLines: 12,
              maxLength: 20000,
              enabled: !isSubmitting,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                labelText: '帖子正文',
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ListenableBuilder(
                  listenable: controller,
                  builder: (context, _) => FilledButton.icon(
                    onPressed:
                        !isSubmitting && controller.text.trim().isNotEmpty
                            ? _submit
                            : null,
                    icon: Icon(
                      isSubmitting
                          ? Icons.hourglass_top_outlined
                          : Icons.save_outlined,
                    ),
                    label: Text(isSubmitting ? '正在保存' : '保存正文'),
                  ),
                ),
                TextButton.icon(
                  onPressed: isSubmitting ? null : onCancel,
                  icon: const Icon(Icons.close),
                  label: const Text('取消编辑'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class ForumCommentEditComposer extends StatelessWidget {
  const ForumCommentEditComposer({
    required this.controller,
    required this.isSubmitting,
    required this.submitErrorMessage,
    required this.onSubmit,
    required this.onCancel,
    super.key,
  });

  final TextEditingController controller;
  final bool isSubmitting;
  final String? submitErrorMessage;
  final Future<void> Function(String content) onSubmit;
  final VoidCallback onCancel;

  Future<void> _submit() async {
    final content = controller.text.trim();
    if (content.isEmpty || isSubmitting) {
      return;
    }

    await onSubmit(content);
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '编辑评论',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            if (submitErrorMessage != null &&
                submitErrorMessage!.isNotEmpty) ...[
              const SizedBox(height: 12),
              _ForumEditInlineErrorCard(
                title: '评论编辑失败',
                message: submitErrorMessage!,
                retryLabel: '重试保存',
                onRetry: _submit,
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              minLines: 3,
              maxLines: 6,
              maxLength: 2000,
              enabled: !isSubmitting,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                labelText: '评论内容',
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ListenableBuilder(
                  listenable: controller,
                  builder: (context, _) => FilledButton.icon(
                    onPressed:
                        !isSubmitting && controller.text.trim().isNotEmpty
                            ? _submit
                            : null,
                    icon: Icon(
                      isSubmitting
                          ? Icons.hourglass_top_outlined
                          : Icons.save_outlined,
                    ),
                    label: Text(isSubmitting ? '正在保存' : '保存评论'),
                  ),
                ),
                TextButton.icon(
                  onPressed: isSubmitting ? null : onCancel,
                  icon: const Icon(Icons.close),
                  label: const Text('取消编辑'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ForumEditInlineErrorCard extends StatelessWidget {
  const _ForumEditInlineErrorCard({
    required this.title,
    required this.message,
    required this.retryLabel,
    required this.onRetry,
  });

  final String title;
  final String message;
  final String retryLabel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Text(message),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: Text(retryLabel),
            ),
          ],
        ),
      ),
    );
  }
}

class _ForumEditInlineSuccessCard extends StatelessWidget {
  const _ForumEditInlineSuccessCard({
    required this.message,
  });

  final String message;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      color: colorScheme.tertiaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(
              Icons.check_circle_outline,
              color: colorScheme.onTertiaryContainer,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: TextStyle(color: colorScheme.onTertiaryContainer),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
