---
maintenance: frozen
---

# Android 评论通知回流双站复验 · 2026-12-22

[通知专题](../features/notification-center-deepening.md#flutter-forum-target) · [双站连接](../frontend/client-server-connection-plan.md#android-dual-instance) · [第五批记录](f4-flutter-native-android-dual-instance-2026-12-17.md)

## 验收条件

从 `dev@a3b228c6` 导出 Flutter 工程，文档交接为 `77b183ab`。使用 API 35、arm64、16 KB 页的两台独立 Play Store AVD，手机 1280 × 2856，平板横屏 2560 × 1600。通过 ADB、UIAutomator、屏幕抽查、API 执行记录与 SQLite 交叉核对。使用脚本操作真实应用与 Chrome，设备结果仅覆盖本次环境。

两套 .NET 10 实例只监听 `127.0.0.1`。每站有独立的数据库、临时密钥、日志、上传目录和开发种子。分别执行 DbMigrate `doctor → apply → verify → doctor`，确认只创建了临时库。通过 `adb reverse` 把两站 HTTPS 入口接到每台模拟器。OpenSSL 严格校验、两站实例发现、OIDC 元数据和 JWKS 均通过。Chrome 使用临时用户 CA，两台设备均显示两站连接安全并读到各自实例 ID。

| 站点 | Gateway 与 issuer | API / Auth 端口 | 实例 ID |
| --- | --- | --- | --- |
| A | `https://localhost:18500/` | 18510 / 18520 | `be785424-82cf-40c2-a423-16200032a454` |
| B | `https://localhost:19500/` | 19510 / 19520 | `cba0292d-15a3-4e8e-b1f5-104063a7ff43` |

## 构建与实装

沿用 `RADISH_ENVIRONMENT=development`、`RADISH_GATEWAY_BASE_URL=https://localhost:18500` 和 `RADISH_ALLOW_LOCAL_DEVELOPMENT_CERTIFICATES=false`。包名 `com.radish.client`，版本 `26.8.2+1`，本机 Android Debug 证书摘要 `5ae439a542a520b5baea7f4d969e9757f4c22b5714eaa7ec6255ae68a7474471`。专用入口仅在隔离工程内给 Dart 默认安全上下文加载本轮测试 CA 的公开证书，保留主机名与证书链校验。未修改产品信任策略、宿主机信任配置或既有 AVD。

| APK | SHA-256 | 用途 |
| --- | --- | --- |
| 第五批原包 Release | `038b34d7ce2e2aa861b8af96021ccd3913620414ea036e1f21c8051194844d04` | 复核历史原包 |
| 新版 Profile 专用包 | `78d34b63a0d97cc6a139c8d057d612abd9958ec9f15ecb0230c6702e371fa8e2` | A 站登录、读取和失效目标检查 |
| 新版 Release 专用包 | `b7e9bbba417f902ede39a525a82e28687fde849cdb351c7bfbec250fd8bfe6c2` | 真实评论回流双站验收 |
| 新版 Release 默认入口 | `a5424ec8a0ef616e9a4ba65c6a4acbfaba9c0d05041807bac155ea3a4e20b57a` | 相同代码无额外信任的对照 |

原包通过[三 ABI 核验脚本](../../Clients/radish.flutter/tool/check-android-candidate.mjs)。本轮仅构建 arm64 Flutter 引擎与 AOT。两份新 Release 分别核对签名、16 KB ZIP 对齐、非调试 Manifest、OIDC 入口、收件箱读写标记和 CA 差异。arm64 引擎与原包逐字节一致。未覆盖三 ABI 分发验证，Profile 可调试且不用于 Release 结论。

Gradle 离线构建最初因缺少 Android Lint `31.11.1` 的 `intellij-core` 与 `kotlin-compiler` 失败。经授权从 Google Maven 取回该版本，核对上游摘要、长度与 ZIP 完整性后仅给临时工程提供这两个构件。再次离线执行 `:app:testDebugUnitTest :app:assembleRelease`，JVM 10 项通过，Release Lint、R8 和打包通过。未调整依赖、锁文件或仓库检查脚本。

## 真实评论与已读核对

在两个临时站点，种子账号 `20002` 通过授权码和 PKCE 登录并调用 `Post/Publish` 发布源帖。仅在本轮隔离库复制源帖构造相同内部 ID `900000000000000001`，每站使用独立公开 ID。账号 `20001` 通过 `Comment/Create` 分别发两条根评论。等两站 Outbox 完成投递，在接收方 `GetInbox` 确认每条 `PostCommented` 的分组、公开 ID 和评论 ID。B 首次等候窗口结束时任务尚未投递，随后读取已有结果，未重发评论。

每站由评论作者通过 `Comment/Delete` 删除较早一条。再读收件箱，原分组仍存在，目标变为 `None`，原因为 `Notification.Target.Deleted`。另一条保留 `ForumPost` 目标。两站各有 3 个未读组，含一条独立的社区徽章通知。

| 数据 | A | B |
| --- | --- | --- |
| 帖子公开 ID | `pst_84de5884065b44e682aa3ac14b7cbe5e` | `pst_8f1f7d62e41b4d20b4953120dea22c13` |
| 有效评论 ID | `2135365409749073920` | `2135365542213582848` |
| 有效分组 ID | `2135365533753671680` | `2135365785642598400` |
| 已删除评论的分组 ID | `2135365533560733696` | `2135365785458049024` |

### Release 专用包

1. 手机、平板通过 Chrome 分别登录 A 站。从发现页打开通知，点击已删除评论的只读行，两台均停留在面板，未写已读。手机先打开有效评论，A 未读组数从 3 变 2，B 仍为 3。平板手动刷新后从已读通知进入，未重复写入。
2. 两端退出 A，验证 B 地址与实例 ID，保存后确认切换。游客页面显示 B 的内容。两端重新登录 B，点击已删除目标同样留在面板。平板先打开有效评论，B 从 3 降至 2，手机刷新后重开已读通知。此后在平板上显式将已删除评论的分组标为已读，B 降至 1，A 保持 2。
3. 上述四次打开均从详情视图读取到“通知回流”、本站完整公开地址、目标评论 ID 和对应评论正文，未出现定位失败。系统 Back 均返回原发现页。每站 `Post/GetById` 和 `Comment/GetNavigation` 各执行两次。`MarkInboxGroupsAsRead` 在 A 执行一次、B 两次，`MarkAsRead` 均未调用。两站 `NotificationInboxState` 最终的版本、未读组数、未读事件数分别为 `(4, 2, 2)` 和 `(5, 1, 1)`，与分组和接收记录一致。
4. 退出 B，重新核对地址与 A 的实例 ID 后切回构建站点。两端重新登录 A，均看到 2 组未读，A 的有效评论已读、已删除评论仍未读。再次回读两台设备的 APK，摘要均为 `b7e9bbba…`。全程未因切站重新安装。

## 对照结果与剩余问题

- **默认入口受本机信任阻塞。** 四份包均在两台设备安装后从 `pm path` 取回 APK 核对摘要。第五批原包在 A 登录前提示无法验证服务器，主动验证 B 时提示证书错误。新版默认入口 Release 覆盖安装后，因保留了 A 的实例记录，停在服务器恢复页，重试 A 及重选 B 均提示证书错误。仅清空两台临时 AVD 的应用数据后再测，新包与第五批原包表现一致。两站接收者换码计数保持在默认入口复核前的 8 和 5。原包双站连接与默认入口的真实评论回流仍需 Flutter 和 Chrome 共同信任的两个 HTTPS 站点。
- **断站提示存在歧义。** 在专用包已退出、当前站点仍为 A 时，仅停止 B 的 Gateway。两台设备验证 B 时，保留反向转发均提示无法验证证书，撤下 B 转发均提示无法连接。恢复同一证书、端口、实例和转发后两端均验证通过，未切换当前服务器。不能只凭该提示判断证书失效。
- **手机通知行时间过长。** 手机的 `voLastOccurredAtUtc` 按原始 UTC 字符串单行展示，屏幕抽查可见时间被截断，“查看评论”文字落在省略区。箭头、读态和整行点击仍有效，UIAutomator 能读取完整语义。平板横屏可见完整文字。后续可缩短时间显示并优先保留操作提示，补窄屏回归。
- 本轮未验证真机、正式签名、外部分发、其他原生平台或真实失权场景。失权目标只覆盖共享层自动化。原包与临时专用包结论分别保留。

## 清理

移除四条转发，停止临时手机、平板、ADB 与两站共六个宿主。复核进程已退出，5037、5554–5557 和两站六个端口均无监听。本轮独立临时目录约 8.9 GiB，已移除并确认不存在，包含两份 AVD、私钥、测试库、日志、截图、临时工具仓库和新构建包。保留第五批原包、原有两台 AVD 与常规构建缓存。
