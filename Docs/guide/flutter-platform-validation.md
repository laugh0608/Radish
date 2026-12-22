---
maintenance: living
---

# Flutter 平台验证步骤

入口见[验证基线](validation-baseline.md)。按[客户端连接规划](../frontend/client-server-connection-plan.md)区分构建端点、运行时选站与各平台能力。下列命令用于已具备所需依赖的环境，构建、模拟器、真机、签名与外部分发分别记录。

## Flutter 构建前字体准备

在干净签出中，先进入 `Clients/radish.flutter` 并运行 `node tool/prepare-serif-font.mjs`，再执行 Flutter 测试或构建。已有字体缓存可用 `--verify` 离线复查。[固定版本与离线导入](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/assets/fonts/noto/README.md)

## Flutter Android 平台测试 JDK 说明

`Clients/radish.flutter` 的 Dart 层回归继续使用：

```bash
flutter test
```

在 `Clients/radish.flutter` 使用已有依赖定向回归。下列用例覆盖服务器选择、回调与实例绑定、最近访问、平台存储、收件箱协议、分组已读、单站 401 会话保护及模拟双站通知回流。

```bash
flutter test --no-pub test/native_instance_discovery_test.dart test/instance_auth_test.dart \
  test/instance_follow_ups_test.dart test/notification_repository_test.dart \
  test/notification_inbox_controller_test.dart test/radish_api_client_test.dart test/smoke_test.dart \
  test/platform_persistence_test.dart test/platform_services_test.dart
```

Android JVM 单测覆盖原生 OIDC 回调解析、待取队列和外部 ID 字符串化。无实例归属的外部论坛自动跳转已停用。使用 Android Studio 自带 JBR，在 macOS 的 `Clients/radish.flutter/android` 目录运行 `./gradlew :app:testDebugUnitTest`。Windows 本机执行这类测试时，不要使用系统默认 `java`。如果默认 JDK 是 `25.x`，当前 Gradle / Kotlin DSL 可能会在脚本解析阶段失败。

Windows 下先把 `JAVA_HOME` 指向 Android Studio 自带 JBR，再运行 Gradle。

```powershell
cd Clients/radish.flutter/android
$env:JAVA_HOME='D:\Program Files\JetBrains\Android Studio\jbr'
.\gradlew.bat :app:testDebugUnitTest
```

如果 Android Studio 安装路径不同，使用对应安装目录下的 `jbr`。不要为了这条测试链路改用 Oracle / 系统默认 JDK，也不要把该失败误判为 Flutter handoff 或 OIDC 业务代码回归。

## Flutter iOS 原生构建说明

修改 `Clients/radish.flutter` 下 iOS 壳层、OIDC callback、安全存储、entitlements 或插件接线后，除 Dart 测试与 `flutter analyze` 外，至少执行无签名 Simulator build 与 RunnerTests build-for-testing：

```bash
cd Clients/radish.flutter
node tool/prepare-serif-font.mjs
flutter build ios --simulator --debug --no-codesign

cd ios
xcodebuild build-for-testing -quiet \
  -project Runner.xcodeproj \
  -scheme Runner \
  -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO
```

该门禁只验证 iOS 编译、Flutter plugin、Swift / Objective-C 与原生测试接线，不会启动 Gateway / Auth / API 或 Simulator，也不能替代 phone / tablet 真实运行验收。iOS 本地开发证书必须由运行命令显式 opt-in；Apple Team、签名、provisioning、真机和分发继续属于独立后置门禁，不提交到仓库。

## Flutter Android 人工验收分层

截至 `2026-05-04`，Flutter Android MVP 第一轮 RC 已完成并给出 Go 结论。后续若改动 `Clients/radish.flutter` 下 Android 壳层、`discover / forum / docs / profile` 原生页面、handoff、Android Back、OIDC 回调、本地复访状态、签名配置或 release 构建脚本，仍应按本节补对应开发阶段或 release 前验证。当前人工验收优先覆盖已经具备真实入口、真实数据或可稳定手工触发的链路：登录、退出、会话恢复、`discover / forum / docs / profile` 真实读取、forum feed、forum detail、评论阅读、评论分页、评论发布 / 回复、纯文本发帖与失败草稿保留、detail 原地登录续接、docs 搜索 / 内链、公开商城列表与商品详情、登录态单商品购买、订单 / 背包 / 钱包回流、公开详情链接复制、profile 复访、最近访问公开路由、轻回应发布，以及已登录壳层的通知列表回流和单组已读。

**通知回流。** [双 AVD 专用包](../records/f4-flutter-native-android-dual-instance-2026-12-17.md)当时只验证了旧列表与已读隔离。[共享层改动](../features/notification-center-deepening.md#flutter-forum-target)已通过自动回归，[新版专用包](../records/f4-flutter-android-notification-return-2026-12-22.md)也已在两台 AVD 验证真实回流。默认入口须用两端共同信任的 HTTPS 复验。分别记录 APK 摘要，在两站同编号帖子下分别用另一账号发出真实评论。接收账号从 `PostCommented` 进入本站帖子，核对帖子公开 ID、评论定位和来源标签页返回。读完 A 站后确认 B 站同编号分组仍未读。不可用目标仅展示内容和已读操作。

单组已读成功后按摘要核对未读组数与事件数，失败保留原状态并提示。打开可跳转的未读论坛通知时也会尝试标记已读，失败不阻断详情打开。系统推送、完整通知中心、批量已读、删除通知和通知设置仍在 Android MVP 范围外。

**帖子详情登录回流。** 游客从轻回应区、评论区或发帖入口登录后，应分别回到对应区域或输入表单。轻回应发布只刷新回应墙和成功提示，发布根评论或回复只局部更新评论区。具体步骤见 [Flutter README](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/README.md)。

Android MVP 本地 release APK 发布候选当前已完成首轮收口。涉及 Android 包身份、release signing、main manifest 权限、Gateway 基址或 RC 构建脚本时，除 Dart / Android 平台自动化外，还应确认：

- `flutter build apk --release` 可产出 APK
- release 包包含 main manifest 的 `INTERNET` 权限
- Android 包身份保持 `com.radish.client`，应用显示名保持 `Radish`
- 未配置正式签名时仍可回落到 debug signing 完成本地 RC 构建验证
- 若准备外部分发，`.\gradlew.bat :app:checkReleaseSigningConfig` 应通过；该检查只验证签名材料前置，不提交真实密钥
- 真实 `android/key.properties`、`.jks` 与 `.keystore` 不进入版本库
- 真机使用 `localhost` 访问本机 Gateway 时，按实际端口设置 ADB 反向转发，检查基础读取与关键样式。登录另需启用[原生发现](./configuration.md#native-discovery)，确认 Flutter 与系统浏览器均信任站点

**双实例验收。** 用[候选核验脚本](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/tool/check-android-candidate.mjs)核对指定 APK 的签名、构建站点标记和 SHA-256，按[实测记录](../records/f4-flutter-native-android-dual-instance-2026-12-17.md)回读两台设备的安装摘要。分别验证登录与退出、A → B → A、同编号内容、草稿处理、进程重建和单站故障恢复。单独加载临时 CA 的专用包须单列摘要和结果，原包仍需独立通过证书校验与业务流程。
