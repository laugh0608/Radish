import 'package:flutter/material.dart';

import '../../core/layout/radish_window_class.dart';
import '../../core/network/native_instance_discovery.dart';
import '../../core/theme/radish_theme.dart';
import '../../shared/icons/radish_icons.dart';
import '../../shared/widgets/radish_state_chip.dart';
import 'active_server_store.dart';
import 'server_selection_controller.dart';

part 'server_switch_dialog.dart';

/// 登录可能来自任一详情页，统一从应用导航器展示当前登录目标。
final class ServerSelector {
  ServerSelector(this.controller);

  final ServerSelectionController controller;
  GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  GlobalKey<NavigatorState> get navigatorKey => _navigatorKey;
  bool _visible = false;

  void resetNavigation() {
    _navigatorKey = GlobalKey<NavigatorState>();
    _visible = false;
  }

  Future<void> openSettings({bool hasDraft = false}) async {
    // 详情、付款和编辑窗口需要先走各自的离开确认。
    if (navigatorKey.currentState?.canPop() == true) return;
    await _open(forLogin: false, hasDraft: hasDraft);
  }

  Future<bool> confirmLogin() => _open(forLogin: true);

  Future<bool> _open({required bool forLogin, bool hasDraft = false}) async {
    final context = navigatorKey.currentState?.overlay?.context;
    if (context == null || _visible) return false;
    _visible = true;
    final compact = RadishWindowClassResolution.fromWidth(
          MediaQuery.sizeOf(context).width,
        ) ==
        RadishWindowClass.compact;
    final panel = _ServerPanel(
        controller: controller, forLogin: forLogin, hasDraft: hasDraft);
    try {
      final confirmed = compact
          ? await showModalBottomSheet<bool>(
              context: context,
              useSafeArea: true,
              isScrollControlled: true,
              builder: (context) => Padding(
                padding: EdgeInsets.only(
                    bottom: MediaQuery.viewInsetsOf(context).bottom),
                child: SafeArea(top: false, child: panel),
              ),
            )
          : await showDialog<bool>(
              context: context,
              builder: (context) => Dialog(
                child: ConstrainedBox(
                  constraints:
                      const BoxConstraints(maxWidth: 560, maxHeight: 720),
                  child: panel,
                ),
              ),
            );
      return forLogin && confirmed == true;
    } finally {
      _visible = false;
      if (controller.candidate != null ||
          controller.status == ServerSelectionStatus.checking ||
          controller.status == ServerSelectionStatus.checkFailed) {
        controller.discardCandidate();
      }
    }
  }
}

class _ServerPanel extends StatefulWidget {
  const _ServerPanel(
      {required this.controller,
      required this.forLogin,
      required this.hasDraft});

  final ServerSelectionController controller;
  final bool forLogin;
  final bool hasDraft;

  @override
  State<_ServerPanel> createState() => _ServerPanelState();
}

class _ServerPanelState extends State<_ServerPanel> {
  final _addressFocus = FocusNode();
  late ServerIdentity? _shown = widget.controller.saved;
  late final _address = TextEditingController(
    text: widget.controller.candidate?.origin ?? _shown?.origin,
  );

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_syncAddress);
  }

  void _syncAddress() {
    final controller = widget.controller;
    final saved = controller.saved;
    if (saved != null &&
        (_shown != saved ||
            controller.status == ServerSelectionStatus.verified)) {
      _shown = saved;
      _address.text = saved.origin;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncAddress);
    _addressFocus.dispose();
    _address.dispose();
    super.dispose();
  }

  void _verify() {
    _addressFocus.unfocus();
    widget.controller.verify(_address.text);
  }

  void _confirmSwitch({ServerIdentity? saved}) {
    _addressFocus.unfocus();
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ServerSwitchDialog(
        controller: widget.controller,
        saved: saved,
        hasDraft: widget.hasDraft,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = theme.extension<RadishThemeTokens>()!;
    final controller = widget.controller;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final saving = controller.status == ServerSelectionStatus.saving;
        final canSwitch = !widget.forLogin && controller.onActivate != null;
        final saved = controller.saved;
        final active = controller.active;
        return SingleChildScrollView(
          padding: const EdgeInsets.all(RadishSpacing.xLarge),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Expanded(
                  child: Text(widget.forLogin ? '选择登录服务器' : '服务器选择',
                      style: theme.textTheme.headlineSmall),
                ),
                IconButton(
                  tooltip: '关闭',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(RadishIcons.clear),
                ),
              ]),
              const SizedBox(height: RadishSpacing.medium),
              if (!controller.recovering)
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: tokens.actionSoft,
                    borderRadius: BorderRadius.circular(RadishRadii.medium),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(RadishSpacing.large),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Icon(RadishIcons.server,
                              color: tokens.action, size: 18),
                          const SizedBox(width: RadishSpacing.small),
                          Expanded(
                              child: Text('当前服务器',
                                  style: theme.textTheme.titleMedium)),
                        ]),
                        const SizedBox(height: RadishSpacing.small),
                        SelectableText(controller.currentServer),
                        if (active != null)
                          Text('实例 ID  ${active.instanceId}',
                              style: theme.textTheme.bodySmall),
                        if (widget.forLogin) ...[
                          if (theme.platform == TargetPlatform.android) ...[
                            const SizedBox(height: RadishSpacing.small),
                            Text('登录前会验证当前服务器。旧版登录记录无法确认归属，升级后请重新登录。',
                                style: theme.textTheme.bodySmall),
                          ],
                          const SizedBox(height: RadishSpacing.medium),
                          FilledButton(
                            onPressed: saving
                                ? null
                                : () => Navigator.pop(context, true),
                            child: const Text('在当前服务器登录'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              if (canSwitch &&
                  controller.buildServer != null &&
                  (controller.recovering ||
                      controller.currentServer != controller.buildServer))
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: saving ? null : () => _confirmSwitch(),
                    child: const Text('切回构建服务器'),
                  ),
                ),
              const SizedBox(height: RadishSpacing.large),
              Wrap(
                spacing: RadishSpacing.small,
                runSpacing: RadishSpacing.xSmall,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('官方服务', style: theme.textTheme.titleMedium),
                  const RadishStateChip(
                      label: '暂未开放', icon: RadishIcons.locked),
                ],
              ),
              const Divider(height: RadishSpacing.xxLarge),
              Text('自部署服务器', style: theme.textTheme.titleMedium),
              const SizedBox(height: RadishSpacing.xSmall),
              Text(
                switch ((controller.onActivate != null, widget.forLogin)) {
                  (false, _) => '目前仅支持验证并保存地址。登录和浏览内容仍使用当前服务器。',
                  (true, true) => '保存地址后，可在游客菜单中切换服务器。',
                  (true, false) when !controller.verifySavedOnRestore =>
                    '地址仅保存在本机。切换前请先验证地址，再确认切换。',
                  _ => '地址仅保存在本机。确认切换后才会从新服务器加载内容。',
                },
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: tokens.textMuted),
              ),
              if (controller.saved case final saved?) ...[
                const SizedBox(height: RadishSpacing.medium),
                _ServerIdentityView(identity: saved, label: '本机已保存'),
              ],
              if (controller.damaged) ...[
                const SizedBox(height: RadishSpacing.small),
                Text('本机记录不完整，请重新验证地址后替换。',
                    style: TextStyle(color: tokens.error)),
              ],
              const SizedBox(height: RadishSpacing.large),
              TextField(
                key: const Key('server-address'),
                focusNode: _addressFocus,
                controller: _address,
                enabled: !controller.locked,
                keyboardType: TextInputType.url,
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  labelText: '服务器地址',
                  hintText: 'https://',
                  prefixIcon: Icon(RadishIcons.link),
                ),
                onChanged: (_) => controller.discardCandidate(),
                onSubmitted: (_) => _verify(),
              ),
              const SizedBox(height: RadishSpacing.medium),
              _VerificationResult(controller: controller, onVerify: _verify),
              if (canSwitch &&
                  saved != null &&
                  controller.status == ServerSelectionStatus.verified &&
                  (controller.recovering || saved != active)) ...[
                const SizedBox(height: RadishSpacing.medium),
                FilledButton(
                  onPressed: () => _confirmSwitch(saved: saved),
                  child: const Text('切换到已保存的服务器'),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _ServerIdentityView extends StatelessWidget {
  const _ServerIdentityView({required this.identity, required this.label});
  final ServerIdentity identity;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = theme.extension<RadishThemeTokens>()!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.labelLarge),
        SelectableText(identity.origin, style: theme.textTheme.bodyMedium),
        SelectableText('实例 ID  ${identity.instanceId}',
            style:
                theme.textTheme.bodySmall?.copyWith(color: tokens.textMuted)),
      ],
    );
  }
}

class _VerificationResult extends StatelessWidget {
  const _VerificationResult({required this.controller, required this.onVerify});

  final ServerSelectionController controller;
  final VoidCallback onVerify;

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<RadishThemeTokens>()!;
    final candidate = controller.candidate;
    final saved = controller.saved;
    final replacing = saved != null || controller.damaged;
    final status = controller.status;
    final busy = status == ServerSelectionStatus.reading ||
        status == ServerSelectionStatus.checking ||
        status == ServerSelectionStatus.saving;
    final message = switch (status) {
      ServerSelectionStatus.reading => '正在读取本机记录…',
      ServerSelectionStatus.readFailed => '无法读取本机记录，请重试。',
      ServerSelectionStatus.checking => '正在验证服务器…',
      ServerSelectionStatus.checkFailed =>
        discoveryFailureText(controller.failure!),
      ServerSelectionStatus.saving => '正在保存…',
      ServerSelectionStatus.saveFailed => '保存失败，请重试。',
      ServerSelectionStatus.verified => '已保存，服务器验证通过。',
      ServerSelectionStatus.awaitingConfirmation
          when saved?.origin == candidate?.origin =>
        '同一地址的实例 ID 已改变，请核对后再替换。',
      ServerSelectionStatus.awaitingConfirmation
          when saved?.instanceId == candidate?.instanceId =>
        '此实例的地址已改变，请核对后再替换。',
      _ => null,
    };
    final action = switch (status) {
      ServerSelectionStatus.readFailed => ('重试读取', controller.restore),
      ServerSelectionStatus.saveFailed => ('重试保存', controller.save),
      ServerSelectionStatus.awaitingConfirmation => (
          replacing ? '确认替换' : '确认保存',
          controller.save
        ),
      ServerSelectionStatus.verified || ServerSelectionStatus.checkFailed => (
          '重新验证',
          onVerify
        ),
      _ => ('验证地址', onVerify),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (message != null)
          Semantics(
            liveRegion: true,
            child: Text(message,
                style: TextStyle(
                  color: busy
                      ? tokens.textMuted
                      : status == ServerSelectionStatus.verified
                          ? tokens.success
                          : tokens.error,
                )),
          ),
        if (candidate != null) ...[
          const SizedBox(height: RadishSpacing.small),
          _ServerIdentityView(
            identity: candidate,
            label: replacing ? '待确认的新服务器' : '验证通过，请核对',
          ),
        ],
        if (busy) ...[
          const SizedBox(height: RadishSpacing.small),
          const LinearProgressIndicator(),
        ] else ...[
          const SizedBox(height: RadishSpacing.small),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.tonal(
                onPressed: action.$2, child: Text(action.$1)),
          ),
        ],
      ],
    );
  }
}

String discoveryFailureText(InstanceDiscoveryFailure error) => switch (error) {
      InstanceDiscoveryFailure.invalidAddress =>
        '请输入完整的 HTTPS 站点地址，不含路径、参数或账号。',
      InstanceDiscoveryFailure.untrustedCertificate => '无法验证服务器证书，请核对域名和证书。',
      InstanceDiscoveryFailure.secureConnectionFailed =>
        '无法建立安全连接，请确认服务器正在运行，并检查网络、域名和证书后重试。',
      InstanceDiscoveryFailure.timeout => '验证超时，请稍后重试。',
      InstanceDiscoveryFailure.network => '无法连接服务器，请检查网络和地址。',
      InstanceDiscoveryFailure.redirect => '服务器要求跳转，请直接填写最终地址。',
      InstanceDiscoveryFailure.unavailable => '服务器暂时不可用，请稍后重试。',
      InstanceDiscoveryFailure.unsupported => '此站点未开启实例发现或版本过旧。',
      InstanceDiscoveryFailure.invalidResponse => '站点返回的实例信息无效，请核对地址。',
      InstanceDiscoveryFailure.responseTooLarge => '站点返回的信息过大，已停止验证。',
      InstanceDiscoveryFailure.incompatibleProtocol => '此服务器与当前客户端版本不兼容。',
      InstanceDiscoveryFailure.missingCapability => '此服务器缺少必要的登录能力。',
      InstanceDiscoveryFailure.issuerMismatch => '登录服务地址与所填地址不一致，已停止验证。',
    };
