---
maintenance: frozen
---

# 2026 年 12 月 22–23 日提交与文档复核

按北京时间核对 `dev` 上 `774d35fd..d71f5f5b` 的 19 个提交，累计涉及 170 个文件。本次文档收尾提交另计。下表按提交顺序记录当时的实现和证据，后续修复单列。

## 12 月 22 日 · 文档同步与通知回流

| 提交 | 代码、文档与验证范围 |
| --- | --- |
| `b50d8dfb` | [固定文档同步](../guide/document-system.md#built-in-sync)只分离含仓库元数据键且闭合的文件头。首页支持嵌套数据，普通标题、列表和未闭合分隔保留为正文。标题、摘要和首版修订使用同一份正文。 |
| `0066efa4` | [数据库指南](../guide/database-overview.md)与[部署流程](../deployment/guide.md)区分新库、升级和管理员初始化，明确 DbMigrate 的 `doctor`、`apply` 与 `verify` 顺序。未执行部署。 |
| `b0338db4` | [论坛公开入口](../features/forum-public-app.md)区分可分享地址与登录后续接的操作。多端和业务专题分别标明已实现能力与各端验收范围。 |
| `25289ee3` | [Markdown 检查](../guide/validation-baseline.md)覆盖全仓链接与本机路径。固定文档排除各级 README，检查路径键、页面与生成目录的 slug 冲突，包含 80 字符截断。 |
| `0256e1b3` | [专题地图](../planning/topics.md)归并路线、专题与记录入口。[文档治理复核](document-governance-review-2026-12-22.md)保留固定页同步与工具验证结果。 |
| `a3b228c6` | [Flutter 评论通知回流](../features/notification-center-deepening.md#flutter-forum-target)使用 `GetInbox` 的 `voTarget` 定位帖子与评论，按 `voGroupId` 标记单组已读，隔离会话失效和迟到响应。 |
| `77b183ab` | [移动端交接](../guide/flutter-mobile-handoff.md)区分当时的共享层自动回归与待做的双站设备验证。 |
| `a69b8051` | [Android 双站复验](f4-flutter-android-notification-return-2026-12-22.md)用信任测试 CA 的专用包，在 API 35 手机和平板 AVD 验证评论定位、单组已读隔离和返回。两站帖子内部编号相同，公开 ID、评论和分组 ID 各异。第五批原包和新版默认入口均受本机证书信任阻塞。 |

## 12 月 23 日 · 社区发现、关系链与 Flutter 提示

| 提交 | 代码、文档与验证范围 |
| --- | --- |
| `2e1312eb` | [Flutter 通知面板](../features/notification-center-deepening.md#flutter-notification-layout)为操作提示保留换行空间并使用本地短时间。自动回归和离屏复核通过，未用新构建复测设备。 |
| `3ac22554` | [待解决优先](../features/discover-public-app.md#discover-pending-questions)进入 `/forum/question?sort=pending`。置顶优先，保留已解决问题，详情返回可恢复原页。本机 Gateway 桌面与移动 Web 访客路径已验。 |
| `f7caea87` | [登录态分发复核](feed-visibility-review-2026-12-23.md)在 SQLite 模拟身份下复现禁用帖仍可见、屏蔽作者挤占候选名额。此记录保留修复前结果。 |
| `25e0b415` | [分发修复](../features/forum-features.md#feed-visibility)在关注、最新、热门和推荐统计及分页前排除禁用帖。热门和推荐先过滤双向屏蔽作者再截取候选，计分不变。SQLite 和 PostgreSQL 17.11 均已回归。 |
| `1e0a11f2` | [圈子分页恢复](../features/circle.md#circle-page-recovery)按各分区的 `voTotal` 修正越界页码并重读末页。摘要与列表独立刷新，过期请求不能回写。 |
| `a15387fa` | [发现页续读](../features/discover-public-app.md#discover-feed-pagination)在语言切换后丢弃旧响应，失败保留原游标，按 `voKey` 去重。 |
| `36326a36` | [关系列表](../features/circle.md#circle-page-recovery)区分总数为零与本页没有可见用户，后者保留有效页码和翻页入口。 |
| `b1943b58` | [Flutter 断站提示](../frontend/client-server-connection-plan.md#discovery-failures)区分明确证书异常和一般 TLS 握手失败，保留证书校验。修复后的 Android 设备对照待做。 |
| `00d453e6` | [公开主页关系操作](../features/user-block-relationship-isolation-design.md#profile-relationship)隔离旧主页、旧账号和迟到的关注响应。不同屏蔽关系可能有相同版本，收到通知后重读关系。 |
| `4fab6432` | [双账号联验](../features/circle.md#circle-live-relationships)在 `00d453e6` 经本机 Gateway、OIDC 和隔离 SQLite 验证互关、取消、屏蔽、解除与分发。通知到达前，旧主页收到互动拒绝后仍可点击，未新增关注或私聊会话。 |
| `d71f5f5b` | [互动拒绝处理](../features/user-block-relationship-isolation-design.md#profile-interaction-denied)收到 `UserBlock.InteractionUnavailable` 后立即停用旧操作、清除旧计数、重读关系，阻止迟到的私聊跳转。桌面与移动 Web 模拟登录和接口各通过 16 个场景，真实登录待复验。 |

## 收尾核对

- [架构与进度图](https://github.com/laugh0608/Radish/blob/dev/Docs/architecture/architecture-map.html)保留 168 个节点的标识，补齐发现与问答、公开主页与关系操作、圈子与私域的关联。静态核对 229 条业务依赖、文档与代码路径、解决方案中 19 个工程及 51 条直接项目引用。
- [用户身份语义](../architecture/user-identity-semantics.md#profile-identifiers)与 API 索引按调用点校正。公开资料内容使用 `identifier`，屏蔽使用公开 ID，关注和发起私聊仍需要字符串形式的内部用户 ID。
- 本次复跑 Web 客户端 632 项、后端定向 28 项、Flutter 定向 174 项，全部通过。后端使用既有构建，覆盖固定文档、问答与 SQLite 分发。未重跑 PostgreSQL、真实双账号浏览器链路或 Android 设备。
- [接下来的事项](../planning/current.md#接下来的事项)首项为[双账号复验互动拒绝](../guide/public-navigation-regression.md#profile-denial-check)。以业务拒绝返回时间为准，分开记录主动重读和关系通知触发的刷新。Android 后续按[平台清单](../guide/flutter-platform-validation.md)分别核对默认入口、通知布局与断站提示。
