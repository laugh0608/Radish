import 'package:flutter/material.dart';

import '../../../core/theme/radish_theme.dart';
import '../../../features/notifications/notification_inbox_controller.dart';
import '../../../features/notifications/data/notification_repository.dart';
import '../../../shared/icons/radish_icons.dart';
import '../../../shared/widgets/radish_section_surface.dart';

class RadishNotificationAction extends StatelessWidget {
  const RadishNotificationAction({
    required this.state,
    required this.notificationCount,
    required this.unreadGroupCount,
    required this.onOpen,
    required this.onRefresh,
    required this.enabled,
    super.key,
  });

  final RadishNotificationLookupState state;
  final int notificationCount;
  final int unreadGroupCount;
  final VoidCallback onOpen;
  final VoidCallback onRefresh;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<RadishThemeTokens>()!;
    final icon = state == RadishNotificationLookupState.loading
        ? const SizedBox.square(
            dimension: 17,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Icon(
            state == RadishNotificationLookupState.error
                ? RadishIcons.notificationOff
                : RadishIcons.notifications,
            size: 17,
            color: enabled ? tokens.textMuted : tokens.textMuted.withAlpha(90),
          );
    final visual = SizedBox.square(
      dimension: RadishDensity.minimumTouchTarget,
      child: Center(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: tokens.surfaceMuted,
            borderRadius: BorderRadius.circular(10),
          ),
          child: SizedBox.square(
            dimension: 36,
            child: Center(
              child: unreadGroupCount > 0
                  ? Badge.count(
                      count: unreadGroupCount,
                      maxCount: 99,
                      backgroundColor: tokens.action,
                      textColor: tokens.onAction,
                      child: icon,
                    )
                  : icon,
            ),
          ),
        ),
      ),
    );

    return PopupMenuButton<_NotificationMenuAction>(
      key: const Key('radish-notification-action'),
      enabled: enabled,
      tooltip: enabled ? '通知' : '登录后查看通知',
      onSelected: (action) {
        switch (action) {
          case _NotificationMenuAction.open:
            onOpen();
          case _NotificationMenuAction.refresh:
            onRefresh();
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem<_NotificationMenuAction>(
          enabled: false,
          child: Text(_statusLabel),
        ),
        if (notificationCount > 0)
          const PopupMenuItem<_NotificationMenuAction>(
            value: _NotificationMenuAction.open,
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(RadishIcons.notifications),
              title: Text('查看通知'),
            ),
          ),
        if (state != RadishNotificationLookupState.loading)
          const PopupMenuItem<_NotificationMenuAction>(
            value: _NotificationMenuAction.refresh,
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(RadishIcons.refresh),
              title: Text('刷新通知'),
            ),
          ),
      ],
      child: visual,
    );
  }

  String get _statusLabel {
    return switch (state) {
      RadishNotificationLookupState.idle => '通知尚未检查',
      RadishNotificationLookupState.loading => '正在刷新通知',
      RadishNotificationLookupState.available => '通知 $notificationCount 条',
      RadishNotificationLookupState.empty => '暂无通知',
      RadishNotificationLookupState.error => '通知刷新失败',
      RadishNotificationLookupState.stale => '通知 $notificationCount 条（上次）',
    };
  }
}

enum _NotificationMenuAction { open, refresh }

ModalBottomSheetRoute<NotificationListItem> notificationListRoute(
  BuildContext context,
  NotificationInboxController inbox,
) {
  return ModalBottomSheetRoute<NotificationListItem>(
    capturedThemes: InheritedTheme.capture(
        from: context, to: Navigator.of(context).context),
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => inbox.isCurrent
        ? _RadishNotificationListSheet(inbox: inbox)
        : const SizedBox.shrink(),
  );
}

class _RadishNotificationListSheet extends StatefulWidget {
  const _RadishNotificationListSheet({required this.inbox});
  final NotificationInboxController inbox;

  @override
  State<_RadishNotificationListSheet> createState() =>
      _RadishNotificationListSheetState();
}

class _RadishNotificationListSheetState
    extends State<_RadishNotificationListSheet> {
  String? _markReadIssueMessage;

  Future<void> _markAsRead(NotificationListItem notification) async {
    setState(() => _markReadIssueMessage = null);
    final issue = await widget.inbox.markAsRead(notification);
    if (mounted && widget.inbox.isCurrent) {
      setState(() => _markReadIssueMessage = issue);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.inbox,
        builder: (context, _) => widget.inbox.isCurrent
            ? _buildList(context)
            : const SizedBox.shrink(),
      );

  Widget _buildList(BuildContext context) {
    final tokens = Theme.of(context).extension<RadishThemeTokens>()!;
    final inbox = widget.inbox;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          RadishSpacing.xLarge,
          0,
          RadishSpacing.xLarge,
          RadishSpacing.xLarge,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('通知', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: RadishSpacing.xSmall),
            DefaultTextStyle.merge(
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: tokens.textMuted,
                  ),
              child: Wrap(
                spacing: RadishSpacing.medium,
                children: [
                  const Text('最近站内通知'),
                  Text(
                    '未读 ${inbox.summary.unreadGroupCount} 组（${inbox.summary.unreadOccurrenceCount} 条）',
                  ),
                ],
              ),
            ),
            if (_markReadIssueMessage != null) ...[
              const SizedBox(height: RadishSpacing.medium),
              RadishSectionSurface(
                isMuted: true,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(RadishIcons.error, color: tokens.error, size: 20),
                    const SizedBox(width: RadishSpacing.small),
                    Expanded(child: Text(_markReadIssueMessage!)),
                  ],
                ),
              ),
            ],
            const SizedBox(height: RadishSpacing.medium),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: inbox.items.length,
                separatorBuilder: (context, index) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final item = inbox.items[index];
                  final writing = inbox.isWriting(item.groupId);
                  return _RadishNotificationListTile(
                    notification: item,
                    isMarkingRead: writing,
                    onOpen: item.forumTarget == null || writing
                        ? null
                        : () => Navigator.of(context).pop(item),
                    onMarkAsRead: item.isRead ? null : () => _markAsRead(item),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RadishNotificationListTile extends StatelessWidget {
  const _RadishNotificationListTile({
    required this.notification,
    required this.isMarkingRead,
    required this.onOpen,
    required this.onMarkAsRead,
  });

  final NotificationListItem notification;
  final bool isMarkingRead;
  final VoidCallback? onOpen;
  final VoidCallback? onMarkAsRead;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<RadishThemeTokens>()!;
    final target = notification.forumTarget;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: RadishSpacing.xSmall),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              target == null ? RadishIcons.notifications : RadishIcons.forum,
            ),
            title: Text(
              notification.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: _RadishNotificationSubtitle(
              notification: notification,
            ),
            trailing: target == null
                ? Text(
                    '只读',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: tokens.textMuted,
                        ),
                  )
                : const Icon(RadishIcons.forward),
            onTap: onOpen,
          ),
          if (onMarkAsRead != null)
            Padding(
              padding: const EdgeInsets.only(left: 56, bottom: 4),
              child: FilledButton.tonalIcon(
                onPressed: isMarkingRead ? null : onMarkAsRead,
                icon: isMarkingRead
                    ? const SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(RadishIcons.markRead),
                label: Text(isMarkingRead ? '正在标记' : '标记已读'),
              ),
            ),
        ],
      ),
    );
  }
}

class _RadishNotificationSubtitle extends StatelessWidget {
  const _RadishNotificationSubtitle({required this.notification});

  final NotificationListItem notification;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<RadishThemeTokens>()!;
    final target = notification.forumTarget;
    final time = _notificationTime(notification.createdAt);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (notification.content != null)
          Text(
            notification.content!,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        DefaultTextStyle.merge(
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: tokens.textMuted,
              ),
          child: Wrap(
            spacing: RadishSpacing.medium,
            runSpacing: RadishSpacing.xSmall,
            children: [
              Text(
                '${notification.typeLabel} · ${notification.isRead ? '已读' : '未读'}',
              ),
              if (target != null)
                Text(
                  target.normalizedCommentId == null ? '查看帖子' : '查看评论',
                  style: TextStyle(
                    color: tokens.action,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              if (time != null) Text(time),
              if (notification.occurrenceCount > 1)
                Text('合计 ${notification.occurrenceCount} 条'),
            ],
          ),
        ),
      ],
    );
  }
}

String? _notificationTime(String? value) {
  if (value == null) return null;
  final parsed = DateTime.tryParse(value);
  if (parsed == null || !parsed.isUtc) return null;
  final local = parsed.toLocal();
  String twoDigits(int part) => part.toString().padLeft(2, '0');
  return '${twoDigits(local.month)}-${twoDigits(local.day)} '
      '${twoDigits(local.hour)}:${twoDigits(local.minute)}';
}
