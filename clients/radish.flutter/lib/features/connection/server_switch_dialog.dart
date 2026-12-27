part of 'server_selector.dart';

class _ServerSwitchDialog extends StatefulWidget {
  const _ServerSwitchDialog({
    required this.controller,
    required this.saved,
    required this.hasDraft,
  });

  final ServerSelectionController controller;
  final ServerIdentity? saved;
  final bool hasDraft;

  @override
  State<_ServerSwitchDialog> createState() => _ServerSwitchDialogState();
}

class _ServerSwitchDialogState extends State<_ServerSwitchDialog> {
  ServerIdentity? _target;
  bool _switching = false;
  String? _issue;

  @override
  void initState() {
    super.initState();
    _target = widget.saved;
    if (_target == null) _checkBuildServer();
  }

  Future<void> _checkBuildServer() async {
    final controller = widget.controller;
    try {
      final instance =
          await controller.discovery.discover(controller.buildServer!);
      if (mounted) setState(() => _target = instance.identity);
    } on InstanceDiscoveryFailure catch (error) {
      if (mounted) setState(() => _issue = discoveryFailureText(error));
    }
  }

  Future<void> _activate() async {
    if (_switching || _target == null) return;
    setState(() => _switching = true);
    try {
      // 成功后宿主会替换整棵导航树，不能再从旧路由 pop。
      await widget.controller.onActivate!(_target!);
    } on InstanceDiscoveryFailure catch (error) {
      _failed(discoveryFailureText(error));
    } on ServerSwitchFailure catch (error) {
      _failed(serverSwitchFailureText(error));
    }
  }

  void _failed(String message) {
    if (!mounted) return;
    setState(() {
      _issue = message;
      _switching = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = theme.extension<RadishThemeTokens>()!;
    final target = _target;
    final previous = widget.controller.active;
    final checking = target == null && _issue == null;
    return PopScope(
      canPop: !_switching,
      child: AlertDialog(
        insetPadding: const EdgeInsets.all(RadishSpacing.large),
        scrollable: true,
        title: const Text('切换服务器'),
        content: SizedBox(
          width: 410,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (previous == null && !widget.controller.recovering) ...[
                Text('当前服务器', style: theme.textTheme.labelLarge),
                SelectableText(widget.controller.currentServer),
                const SizedBox(height: RadishSpacing.large),
              ],
              if (previous != null && previous != target) ...[
                _ServerIdentityView(
                    identity: previous,
                    label: widget.controller.recovering ? '上次使用' : '当前服务器'),
                const SizedBox(height: RadishSpacing.large),
              ],
              if (target != null) ...[
                _ServerIdentityView(
                    identity: target,
                    label: widget.saved == null ? '构建服务器' : '即将使用'),
                const SizedBox(height: RadishSpacing.medium),
                if (previous != null &&
                    previous != target &&
                    (previous.origin == target.origin ||
                        previous.instanceId == target.instanceId))
                  Text('服务器地址或实例 ID 已改变，请核对后再继续。',
                      style: TextStyle(color: tokens.error)),
                const Text('确认后将清除本机未完成的登录和已暂停的会话。切换成功后会清空当前游客记录，以游客身份进入新服务器。'),
                if (widget.hasDraft) ...[
                  const SizedBox(height: RadishSpacing.medium),
                  Text('论坛还有未发布的草稿。取消可保留草稿，切换后无法恢复。',
                      style: TextStyle(color: tokens.error)),
                ],
              ] else
                SelectableText(widget.controller.buildServer!),
              if (_switching || checking) ...[
                const SizedBox(height: RadishSpacing.medium),
                const LinearProgressIndicator(),
                const SizedBox(height: RadishSpacing.small),
                Text(checking ? '正在验证构建服务器…' : '正在复验并切换…'),
              ],
              if (_issue case final message?) ...[
                const SizedBox(height: RadishSpacing.medium),
                Semantics(
                    liveRegion: true,
                    child:
                        Text(message, style: TextStyle(color: tokens.error))),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _switching ? null : () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          if (target != null && _issue == null)
            FilledButton(
              onPressed: _switching ? null : _activate,
              child: Text(widget.hasDraft ? '放弃草稿并切换' : '确认切换'),
            ),
        ],
      ),
    );
  }
}

String serverSwitchFailureText(ServerSwitchFailure failure) =>
    switch (failure) {
      ServerSwitchFailure.unreadable => '无法读取上次使用的服务器，请重试或重新选择。',
      ServerSwitchFailure.invalidRecord => '服务器记录不完整，请重新验证并选择服务器。',
      ServerSwitchFailure.identityChanged => '服务器身份已改变，请重新验证并核对实例 ID。',
      ServerSwitchFailure.stale => '当前服务器已变更，请重新打开服务器选择。',
      ServerSwitchFailure.busy => '登录、退出或写入尚未结束，请完成后再切换。',
      ServerSwitchFailure.credentials => '无法清理本机登录记录，请检查安全存储后重试。',
      ServerSwitchFailure.saveFailed => '未能保存切换结果，请重试。',
      ServerSwitchFailure.uncertain => '无法确认本机保存结果，请检查存储后重新选择服务器。',
    };
