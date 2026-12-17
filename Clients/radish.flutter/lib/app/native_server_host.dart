part of 'bootstrap.dart';

/// 仅保存候选的平台始终使用构建地址。支持切站时，整个 Navigator 随服务器更换。
class NativeServerHost extends StatefulWidget {
  NativeServerHost({
    required this.platform,
    required this.buildEnvironment,
    required this.preferences,
    required this.secureValues,
    required this.themePreferences,
    super.key,
  }) : assert(platform.serverSelection != ServerSelectionMode.disabled);

  final RadishPlatformKind platform;
  final AppEnvironment buildEnvironment;
  final StringPreferenceStore preferences;
  final SecureValueStore secureValues;
  final RadishThemePreferenceStore themePreferences;

  @override
  State<NativeServerHost> createState() => _NativeServerHostState();
}

class _NativeServerHostState extends State<NativeServerHost> {
  late final _store =
      ActiveServerStore(widget.buildEnvironment, widget.preferences);
  RadishApp? _app;
  InstanceRequestScope? _requests;
  ServerSelector? _recovery;
  String? _issue;
  bool _busy = false;
  bool get _canSwitch =>
      widget.platform.serverSelection == ServerSelectionMode.switching;

  @override
  void initState() {
    super.initState();
    if (_canSwitch) {
      unawaited(_restore());
    } else {
      // 仅绑定构建站点。忽略任何旧的启用记录，游客启动无需联网发现。
      _install(NativeInstanceDiscovery(widget.buildEnvironment));
    }
  }

  ServerSelector _selector(NativeInstanceDiscovery discovery,
          {bool recovering = false}) =>
      ServerSelector(ServerSelectionController(
        discovery: discovery,
        preferences: widget.preferences,
        verifySavedOnRestore: widget.platform.verifyCandidateOnRestore,
        buildServer: _canSwitch ? widget.buildEnvironment.gatewayBaseUrl : null,
        recovering: recovering,
        onActivate:
            _canSwitch ? (target) => _activate(discovery, target) : null,
      ));

  Future<void> _restore() async {
    if (_busy) return;
    _busy = true;
    if (_issue != null) {
      _recovery?.controller.dispose();
      setState(() {
        _issue = null;
        _recovery = null;
      });
    }
    try {
      final discovery = await _store.restore();
      if (mounted) _install(discovery);
    } on InstanceDiscoveryFailure catch (error) {
      _showRecovery(discoveryFailureText(error));
    } on ServerSwitchFailure catch (error) {
      _showRecovery(serverSwitchFailureText(error));
    } finally {
      _busy = false;
    }
  }

  void _showRecovery(String issue) {
    if (!mounted) return;
    setState(() {
      _issue = issue;
      _recovery = _selector(
          NativeInstanceDiscovery(
            widget.buildEnvironment,
            expected: _store.previous,
          ),
          recovering: true);
    });
  }

  RadishPlatformServices _services() => RadishPlatformServices.forPlatform(
        widget.platform,
        secureValues: widget.secureValues,
        preferences: widget.preferences,
      );

  Future<void> _clearPendingAuth() async {
    // 暂停的会话可能无法解析。仅清理这两个活动键，核对清理结果，保留旧版数据。
    for (final key in [
      SecureAuthorizationAttemptStore.boundStorageKey,
      SecureSessionStore.boundStorageKey,
    ]) {
      final secure = widget.secureValues;
      if (await secure.read(key) == null) continue;
      await secure.delete(key);
      if (await secure.read(key) != null) throw ServerSwitchFailure.credentials;
    }
  }

  Future<void> _activate(
      NativeInstanceDiscovery source, ServerIdentity target) async {
    final old = _app;
    final selector = old?.serverSelector ?? _recovery;
    if (!mounted || !identical(source, selector?.controller.discovery)) {
      throw ServerSwitchFailure.stale;
    }
    final requests = _requests;
    // 本机偏好不经过 API 请求作用域。写完之前不能撤销旧控制器或重读偏好。
    if (_busy ||
        selector?.controller.status == ServerSelectionStatus.saving ||
        old?.themeController?.hasPendingPreferenceWrite == true ||
        requests?.beginSwitch() == false) {
      throw ServerSwitchFailure.busy;
    }
    if (old?.authController.beginServerSwitch() == false) {
      requests?.cancelSwitch();
      throw ServerSwitchFailure.busy;
    }
    _busy = true;
    try {
      final discovery =
          await _store.activate(target, clearPendingAuth: _clearPendingAuth);
      if (mounted) _install(discovery);
    } finally {
      if (identical(_app, old)) {
        requests?.cancelSwitch();
        old?.authController.cancelServerSwitch();
      }
      _busy = false;
    }
  }

  void _install(NativeInstanceDiscovery discovery) {
    final old = _app;
    final recovery = _recovery;
    final next = widget.platform.bindsInstance ? InstanceRequestScope() : null;
    final app = RadishBootstrap._createApp(
      discovery.environment,
      _services(),
      themePreferences: widget.themePreferences,
      serverSelector: _selector(discovery),
      requestScope: next,
    );
    // 通道属于单窗口宿主。切站直接替换接收者，旧页面销毁时不注销新实例。
    PlatformNativeAuthGateway.setCallbackHandler(
      app.authController.onCallbackAvailable,
    );
    _requests?.retire();
    if (old != null) {
      // 同域重建的实例可能复用旧头像 URL。Flutter 默认按 URL 缓存网络图片。
      PaintingBinding.instance.imageCache
        ..clear()
        ..clearLiveImages();
    }
    setState(() {
      _app = app;
      _requests = next;
      _recovery = null;
    });
    // 等旧路由解除监听，避免回调还在处理同一帧中的关闭动作。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      recovery?.controller.dispose();
      old?.serverSelector?.controller.dispose();
      old?.sessionController.dispose();
      old?.authController.dispose();
      old?.themeController?.dispose();
    });
  }

  @override
  void dispose() {
    final app = _app;
    if (app != null) {
      PlatformNativeAuthGateway.removeCallbackHandler(
        app.authController.onCallbackAvailable,
      );
    }
    _requests?.retire();
    _recovery?.controller.dispose();
    _app?.serverSelector?.controller.dispose();
    _app?.sessionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = _app;
    if (app != null) return app;
    final recovery = _recovery;
    return MaterialApp(
      navigatorKey: recovery?.navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: buildRadishTheme(),
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(RadishSpacing.xLarge),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (recovery == null) ...[
                      const CircularProgressIndicator(),
                      const SizedBox(height: RadishSpacing.large),
                      const Text('正在核对服务器…'),
                    ] else ...[
                      const Icon(RadishIcons.server, size: 40),
                      const SizedBox(height: RadishSpacing.large),
                      Builder(
                          builder: (context) => Text('未能恢复服务器',
                              style:
                                  Theme.of(context).textTheme.headlineSmall)),
                      if (_store.previous case final server?) ...[
                        const SizedBox(height: RadishSpacing.medium),
                        SelectableText(server.origin),
                      ],
                      const SizedBox(height: RadishSpacing.medium),
                      Text(_issue!, textAlign: TextAlign.center),
                      const SizedBox(height: RadishSpacing.xLarge),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: RadishSpacing.medium,
                        runSpacing: RadishSpacing.small,
                        children: [
                          OutlinedButton(
                            onPressed: () {
                              unawaited(recovery.controller.restore());
                              unawaited(recovery.openSettings());
                            },
                            child: const Text('重新选择服务器'),
                          ),
                          FilledButton(
                              onPressed: _restore, child: const Text('重试连接')),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
