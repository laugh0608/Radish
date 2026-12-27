# 2026-12-16 至 17 日提交与文档复核

按北京时间核对 `dev` 上截至 `f195d9f8` 的 9 个提交。与 12 月 16 日前的开发基线 `ba445891` 相比，共变更 48 个文件。合并提交按两侧父提交分别核对。

## 12 月 16 日 · PR #79 与回灌

| 提交 | 代码与文档对照 |
| --- | --- |
| `c7509af5` | [Rust 图片扩展](../../lib/radish.lib/Cargo.toml)将 `serde_json` 精确固定到 `1.0.157`。[锁文件](../../lib/radish.lib/Cargo.lock)仅更新该项的版本与摘要，[依赖专题](../features/rust-image-processing-dependency-proposal.md)已登记三项公告。 |
| `5ad68389` | [共享运行日志策略](../../src/Radish.Common/LogTool/Contracts/runtime-log-policy.v1.json)补齐 025–030 六个固定 ID，覆盖论坛列表索引、三项徽章、API Key 和农场。只改日志字段枚举，迁移实现、顺序与账本不变。将登记步骤和注册表测试补入[数据库变更流程](../guide/database-schema-change-governance.md#标准流程)。 |
| `d83c8ffb` | PR #79 将 `dev@5ad68389` 合入 `master@60bfa88d`。合并结果与开发侧父提交的文件树一致。两条本地远端跟踪分支都指向合并提交，后续开发从该点继续。社区徽章、农场、公开 Wiki API Key 试点及 macOS 双实例等前期成果包含在此批。 |

## 12 月 17 日 · Gateway 与 Android

| 提交 | 代码与文档对照 |
| --- | --- |
| `01d24b1c` | [Gateway](../guide/gateway.md#oidc-discovery)为标准发现与 JWKS 增加两条精确 GET 路由。校验公开源后重建转发头，不复制浏览器凭据。原生实例发现仍由 Auth 独立配置。 |
| `031cee43` | [本机 HTTPS 验收](./gateway-oidc-https-2026-12-17.md)核对两站签发方、公钥、错误响应与单站 Auth 故障。关闭原生发现时，标准发现仍正常。 |
| `699c5fed` | [原生宿主](../../clients/radish.flutter/lib/app/native_server_host.dart)承接 Android 与 macOS。Android 支持游客验证、保存与替换候选。未启用的候选重启后不主动联网。 |
| `f54a8e95` | [Android 实例认证](../frontend/client-server-connection-plan.md#android-auth-binding)绑定构建站点，启用独立 v2 凭据与原生回调队列。登录校验 state 和 iss，退出校验本次 state。旧记录保留，升级需重登。 |
| `b64eac2f` | [运行时切换](../frontend/client-server-connection-plan.md#android-runtime-switch)将认证绑定到当前站点。先退出、复验目标，清理并回读待登录和暂停会话，再保存活动站点。覆盖草稿、写入、最近访问和通知隔离。 |
| `f195d9f8` | 新增 [APK 核验工具](../../clients/radish.flutter/tool/check-android-candidate.mjs)，分别记录 [Android 原包与专用包](./f4-flutter-native-android-dual-instance-2026-12-17.md)结果，并定位帖子评论通知无法跳转的原因。 |

Android 运行验收使用 `b64eac2f` 的产品代码。原包在两台 API 35 AVD 上均未通过本机证书校验。额外信任本轮 CA 的专用包完成 A → B → A、登录退出、评论、草稿保护和单站故障恢复。两站评论均从发现页进入。真实帖子评论通知可阅读、可标为已读，无法进入详情。原包、真机和正式分发均未据此放行。

## 收工复核

- [鉴权](../guide/authentication.md)、[配置](../guide/configuration.md)及[排障](../guide/operations-runbook.md)区分标准发现、原生发现与浏览器回调。Android 和 macOS 可启用其他站点，iOS 保留构建站点。部署指南补充按本站发现结果核对签名公钥的步骤。
- [架构与进度图](../architecture/architecture-map.html)以 `f195d9f8` 为复核基线。对照解决方案和工程文件核对 168 个节点、19 个 .NET 工程及 51 条直接工程引用。补充原生回流与通知中心的依赖，区分上次主线合并和后续本地成果。
- 收工时使用已有测试构建复跑 Gateway 元数据路由和迁移日志 ID 检查，共 27 项通过。[Flutter 定向回归](../guide/validation-baseline.md#flutter-android-平台测试-jdk-说明)覆盖六个测试文件，129 项通过。已复核本机原包摘要与签名。未重新启动服务或模拟器，未重新执行数据库迁移、发布或部署。

## 下一步

按[接下来的事项](../planning/current.md#接下来的事项)，先确认[论坛通知回流方案](../features/notification-center-deepening.md#flutter-forum-target)。离线样例提供了历史 `voExtData`，真实旧列表缺失该字段。收件箱已提供分站解析的 `voTarget`，须区分通知 ID 与分组 ID。Android 原包在Flutter 与系统浏览器都信任的 HTTPS 入口复验，修复包再从真实通知验证跳转和返回。
