---
maintenance: living
---

# 论坛应用功能说明

## 概述

正式 Web 从 `/forum` 进入。未登录可读公开帖子、回答、轻回应和回帖。发帖从 `/forum/compose` 进入，登录后在帖子详情内参与讨论。读者无须先打开 WebOS。页面范围见[公开 forum 应用结构](./forum-public-app.md)，跨端分工见[多壳层策略](../frontend/shell-strategy.md)，当前任务与停止线见[当前进行中](../planning/current.md)。

| 要解决的问题 | 先读这里 | 核对重点 |
| --- | --- | --- |
| 如何找到并分享一篇帖子 | [分类与标签](./forum-category-tag.md)、[标签发现与可见性](./forum-tag-public-discovery-seo-design.md)、[公开分享](../frontend/public-seo-sharing.md) | 分类、标签、搜索、旧链接和不可索引状态 |
| 发帖或回帖超时后能否重试 | [论坛内容发布可靠性](../guide/forum-content-write-reliability-governance.md) | 提交意图、创建限频、事务和成功重放。版本规则以 F4-M 为准 |
| 修改和恢复需要哪些权限 | [帖子与回帖版本恢复](./forum-content-version-recovery-design.md)、[旧编辑历史](./forum-edit-history.md) | 当前版本号、完整快照、并发冲突、编辑窗口与次数 |
| 回答、投票和抽奖有哪些不同 | [回答生命周期](./forum-answer-lifecycle-governance-design.md)、[投票](./forum-poll-mvp.md)、[抽奖](./forum-lottery-mvp.md) | 区分附带活动的发帖能力、类型流阅读和实际操作入口 |
| 如何定位某条回复或轻回应 | [讨论区回复关系](./community-discussion-and-chat-ui-governance.md)、[轻回应墙](./forum-quick-reaction-wall.md)、[通知目标](./notification-center-deepening.md) | 根回帖、实际回复对象、轻回应所属帖与通知可用性 |
| 如何区分点赞、收藏与赞赏 | [帖子收藏](./forum-post-bookmark-personal-library-design.md)、[内容赞赏](./forum-content-reward.md) | 切换、设定目标状态和资产幂等分别处理 |
| 内容被限制后，原入口还能做什么 | [屏蔽与互动隔离](./user-block-relationship-isolation-design.md)、[案件与证据](./content-moderation-case-evidence-action-design.md)、[治理操作](../guide/content-moderation.md) | 按当前身份与目标状态重新校验，保留历史证据 |

## 架构概览

- 正式 Web 由 `Frontend/radish.client/src/public/forumRouteState.ts` 负责公开路径解析和生成。`public/forum/PublicForumApp.tsx` 分派页面，`PublicForumDetail.tsx` 协调读取和写入，`PublicForumDetailView.tsx` 渲染 PC 与移动布局。接口调用复用 `@radish/http`。
- `apps/forum/` 同时包含共享组件和旧工作台逻辑。`ForumPostComposer`、`CreateCommentForm`、`CommentNode` 可供正式页面复用。`useForumActions.ts` 中的工作台操作不能据此认定已在公开详情开放。
- 后端从 `Radish.Api/Controllers/` 进入业务服务。内容提交看 `Radish.Service/ForumContentWriteService.cs`，帖子查询和互动分别看 `Radish.Service/Posts/PostService.Query.cs`、`PostService.Interaction.cs` 与 `Radish.Repository/PostRepository.cs`。Flutter 的认证、输入和返回处理见[移动端交接](../guide/flutter-mobile-handoff.md)。

## 已实现功能

### 阅读、分页与排序

| 路径 | 支持的操作与边界 |
| --- | --- |
| `/forum`、`/forum/category/:categoryId` | 全部与分类列表按 `newest` 或 `hottest` 分页。标题、摘要、分类、标签、作者、最近互动和赞评阅用于快速查看 |
| `/forum/search` | 关键词、时间范围、排序和分页共同写入查询参数。支持最近 24 小时、7 天、30 天与自定义范围。返回时恢复搜索上下文 |
| `/forum/tag/:tagSlug` | 使用公开计数与相关主题。旧中文名称直达后转换为规范 slug。被禁用、已删除或不存在的标签清除可索引元数据，相关主题失效只影响该区域 |
| `/forum/question`、`/forum/poll`、`/forum/lottery` | 分别展示问答、投票、抽奖。问答可按待解决、回答数排序，投票可按票数或截止时间排序 |
| `/forum/post/:postId` | 有凭据时按登录身份读取，无凭据时匿名读公开内容。登录回流可以恢复输入、编辑、历史或目标位置。收藏和赞赏仍需用户确认 |

`GET /api/v1/Post/GetList` 的页码从 1 开始，页大小默认 20，超出 1–100 回到 20。常规列表支持 `categoryId`、`tagSlug`、`keyword` 和创建时间范围 `startTime / endTime`。关键词匹配标题、摘要、正文。普通列表先按 `IsTop` 排序，再按以下条件排序。

- `newest` 按创建时间倒序。
- `hottest` 按浏览数 + 2 × 点赞数 + 3 × 评论数倒序，同分看创建时间。
- `essence` 优先精华，再看创建时间。该后端选项不在公开普通列表的排序选择中。

[发现页](./discover-public-app.md)、[圈子](./circle.md)的关注动态和 `/u/:id` 的公开资料都可回到帖子。`UserFollow/GetMyDistributionFeed` 的 `recommend / hot / newest` 属于社区分发，和论坛的类型流、常规列表排序各有独立参数。

<a id="feed-visibility"></a>

### 登录态内容分发

关注动态、最新、热门和推荐只返回当前租户内已发布、已启用且未删除的帖子，并排除[双向屏蔽](./circle.md#屏蔽与关系隔离)的作者。禁用帖不计入 `voTotal`，列表也不返回它的标题、摘要或正文。屏蔽关系不改变公开详情本身的阅读资格。

- `UserFollow/GetMyFollowingFeed` 只取仍在关注的作者，按创建时间倒序分页。`UserFollow/GetMyDistributionFeed` 的 `newest` 无须关注，先排置顶帖，再按创建时间倒序。两者均统计全部符合条件的帖子。
- `hot`（含别名 `hottest`）和 `recommend` 先过滤帖子状态、屏蔽关系和时间窗口，再按创建时间倒序截取最近的可见帖。默认窗口 30 天、上限 500 条。`voTotal` 为截取后的候选数。置顶、计分和分页只作用于这些候选。

2026-12-23 在 SQLite 与 PostgreSQL 17.11 上复验了[原问题](../records/feed-visibility-review-2026-12-23.md)。仓库测试 `UserFollowFeedVisibilityTest` 将候选上限设为 2，覆盖禁用、恢复、租户隔离、双向屏蔽、置顶顺序和跨页总数。相关定向测试 32 项通过，PostgreSQL 专项 58 项通过，两组均含新增的 PostgreSQL 用例。

另以租户 0、9 的模拟登录身份调用控制器并检查序列化结果。两种数据库的结果一致，未经过 HTTP 鉴权、真实账号或浏览器。

- 11 条中禁用 1 条后只剩一页 10 条，两种 ID 的详情均返回业务状态码 404。恢复后重新分为 10 条和 1 条。
- 最近 500 条均来自被屏蔽作者时，热门和推荐均返回较早的 11 条合格帖。屏蔽名单增至 1,202 位作者时结果一致。

同日另经 Gateway 和 OIDC 完成[双账号登录联验](./circle.md#circle-live-relationships)。在隔离 SQLite 中，屏蔽后双方关注动态清空，最新、热门与推荐仅返回各自的帖子。解除后这三类分发恢复，关注动态仍为空。

### 发帖、编辑与草稿

- 正式创作器在半屏与全屏之间切换时保留同一实例。Markdown 与富文本两种输入最终统一保存为 Markdown。正文与回帖中的图片和文档保存 `attachment://{id}`，由渲染端解析为 `/_assets/attachments/*`。贴图使用 `sticker://`。正文与回帖支持 `@提及` 搜索，回帖还可粘贴图片、插入附件和切换预览。
- 分类摘要同步 `categoryId` 和名称，恢复草稿时按当前可用分类核对。只有进入已选列表的标签才生效，精确命中已有标签可在失焦时补入。缺失项会引导用户回到对应设置。服务端另行校验标签创建权限。
- 发帖草稿每账号一份。`apps/forum/utils/forumPostDraftStorage.ts` 按 `userId` 分区并校验 `ownerUserId`，保存标题、正文、分类、标签、模式和问答、投票、抽奖设置。切换账号先清空内存。无归属的旧 `forum_post_draft` 不迁移，损坏、版本不符或归属不符的内容忽略。失败保留草稿，成功只清当前账号记录。
- 帖子与回帖编辑、恢复均核对 `expectedContentRevision`。冲突时保留输入并核对最新版本。恢复使用完整快照创建新版本，不改变互动计数、采纳、活动结果或治理状态。旧 `PostEditHistory / CommentEditHistory` 只供受权回看，缺失分类、标签、附件的记录不能用于精确恢复。

### 评论回复与懒加载

1. 根回帖的 `parentId` 为空。回复根回帖或其下任一子回帖时，`parentId` 始终指向根，`replyToCommentId` 指向实际回复对象。`replyToCommentSnapshot` 和 `replyToUserName` 保留引用上下文。显示固定两级，不能仅靠正文中的提及推断关系。
2. `Comment/GetRootComments` 按页取根，展开后用 `GetChildComments` 分页取子项。深链接通过 `GetNavigation` 确认所在页，补载后定位并高亮。子项补载失败保留当前页，根回帖和轻回应分别展示失败状态。整树 `GetCommentTree` 已[退场](../records/comment-tree-compat-retirement-checklist.md)。
3. 新回帖按返回 ID 合入树中，与实时事件去重。根回帖增加根总数，回复归入对应根下。重复收到同一回帖不能重复计数。树更新看 `apps/forum/utils/commentRealtimeTree.ts` 和 `public/forum/usePublicForumCommentRealtime.ts`。
4. [神评与沙发](./comment-highlight.md)分别标记根回帖和子回帖。收起时优先展示沙发，缺失时可用热门回复预览。`PostCard.tsx` 优先采用帖子自带的神评作者与摘要，批量补查失败不应清掉已有预览。

### 互动与作者操作

| 操作 | 当前行为和容易混淆的地方 |
| --- | --- |
| 帖子与回帖点赞 | `Post/Like` 调用 `ToggleLikeAsync`，废弃参数 `isLike` 不指定目标状态。`UserPostLike` 在服务端持久化。`Comment/ToggleLike` 处理回帖。帖子取回包 `voIsLiked / voLikeCount`，回帖取 `isLiked / likeCount`，不能按请求次数推算结果 |
| 本地点赞显示 | `forumPostLikeState.ts` 用 `forum_liked_posts` 按帖子 ID 缓存显示状态，未按账号分区。切换账号或设备时不能凭图标判断服务端关系。切换请求超时后盲目重发可能反向取消 |
| 表情与轻回应 | 帖子和回帖均支持 reaction。轻回应使用独立接口，作用于整帖，只接收纯文本和 Unicode emoji。贴纸、附件、Markdown 与提及不进入轻回应。个人页“我的轻回应”可返回原帖 |
| 收藏与赞赏 | 私有收藏显式写 `isBookmarked`，在 `/me/content?tab=bookmarks` 回看。赞赏受开关和资格控制，仅面向帖子与回帖，每人对同一目标最多成功一次，固定 1 胡萝卜。回包丢失按原幂等键核对，不更换键重复扣款 |
| 问答 | 回答有独立公开 ID、分页、版本、删除与治理规则。问题作者可采纳、替换和撤销采纳。早期 [MVP](./forum-qa-mvp.md) 仅作历史对照 |
| 投票与抽奖 | 创作器可为帖子附带活动。投票有截止与作者关闭机制。抽奖从符合条件的根回帖作者中按用户去重。公开普通详情不提供提交投票、手动开奖或结束投票动作 |
| 置顶与删除 | 工作台保留管理入口。`Post/SetTop` 以 `Current.IsSystemOrAdmin()` 校验权限。帖子与回帖由作者或管理员软删除并记录操作人。公开详情未开放帖子或回帖删除，回答删除按问答专题执行 |

## 功能协同

### 区分写入失败、回执异常和刷新失败

| 观察到的现象 | 核对与恢复 |
| --- | --- |
| 发帖、回帖、回答或编辑被拒绝 | 先查登录、发布权限、目标可用性、限频和版本冲突。相同账号、目标及内容直接重试复用 `clientSubmissionId`。修改内容、切换身份或目标后重新生成。旧客户端缺键时仅有短窗口指纹保护 |
| 网络中断或回执不符合预期 | 先核对服务端是否已有内容。同一成功提交可重放结果。轻回应使用自己的冷却与重复窗口，点赞、收藏和资产写各走独立契约 |
| 写入已确认，随后读取失败 | `PublicForumCompose.tsx` 收到帖子 ID 后才转详情。`PublicForumDetail.tsx` 在编辑或恢复成功后重新加载。详情、评论或版本页刷新失败时只重试读取，勿将刷新失败当作写入回滚 |
| Flutter 新回答未出现在详情首屏 | [单条回执](./forum-answer-lifecycle-governance-design.md#answer-mutation)需核对帖子与作者，按回答 ID 合并并保留已有采纳状态。详情首屏最多 20 条，总数看 `voAnswerCount`。无法核对时保留输入、先读回，不自动重发。详见[详情页返回与回执](./flutter-native-product-ui-design.md#forum-detail-leave) |

### 分享、通知与失效目标

- 列表、标签、作者和详情使用真实公开 `href`。普通点击通过 `history.state` 保留来源。优先 `Post.PublicId`，旧 long ID 保持字符串精度，只用于兼容读取和定位。旧链接解析成功后用公开 ID 更新 canonical、OpenGraph 和 JSON-LD。Web 运行时复制链接和页面元数据可保留有效 `commentId`。分享与 sitemap 排除 `intent`、回答定位、来源和桌面窗口参数，sitemap 只收帖子地址。不可把内部编号当成缺失标题或摘要。
- 正式 Web 通知按服务端解析的可用 `ForumPost` 目标进入详情，可携带评论 ID。`None` 或不可用目标保留通知阅读，不从正文或业务编号猜链接。Flutter 共享层采用同一目标规则，设备复验见下节。
- 普通读者可举报。Console 的 `Moderation` 将同租户、同目标的多份举报归到一个开放案件，举报快照、复核证据和动作结果追加保存。帖子、回帖、回答、轻回应、商品和商品评价在 Main 处理，聊天消息走跨库可靠任务。禁言与封禁读取 `UserModerationState`。
- 已删除、受限或失权时，旧链接不能绕过详情读取和写入权限。收藏页对不可用内容仅给通用占位，仍可按收藏公开标识移除。历史举报保留安全证据，不能据此恢复目标链接。

## 已知限制与后续计划

- **Android 真实评论回流已通过专用包复验。** [Flutter 共享层](./notification-center-deepening.md#flutter-forum-target)改用收件箱目标和单组已读。[手机与平板](../records/f4-flutter-android-notification-return-2026-12-22.md)均验证本站详情、评论定位、已删除目标和发现页返回。默认入口受本机 CA 信任阻塞。
- **自动抽奖时间偏差仍保留。** [SQLite 记录](./forum-lottery-mvp.md#2026-10-02-日志治理复核与已知限制)中，截止时间读回为 `Unspecified`，`ReliableOutboxRepository` 对非 UTC 值执行 `ToUniversalTime`，在 Asia/Shanghai 下信封时间提前 8 小时。日志回归未证明时间一致或真实通知送达。
- 全文索引、复杂推荐排序、云端多草稿和扩展编辑操作均不作为本页承诺。搜索性能需结合查询与数据规模单独评估，现有索引证据见[论坛计数查询实测](../records/forum-count-index-probe-2026-12-01.md)。

## 验证范围

| 既有证据 | 可以据此确认的范围 |
| --- | --- |
| [Web 浏览](../records/f4-r-r3-p04-public-forum-browse-implementation-2026-08-11.md)、[详情](../records/f4-r-r1-p02-public-detail-implementation-2026-08-08.md) | PC 与移动布局、来源返回、帖子与回帖点赞和 Unicode reaction 写入后反向恢复。详情批次未新建回帖、轻回应、收藏或赞赏 |
| [创作器与版本对比](../records/f4-r-r2-a02-author-list-revisions-forum-compose-implementation-2026-08-11.md)、[版本恢复](../records/f4-m-d-forum-content-revision-stage-acceptance-2026-07-26.md) | 创作器批次检查界面与草稿，未发布或恢复。F4-M-D 另有帖子和根回帖编辑、连续恢复、双标签冲突与保留输入的实测 |
| [macOS 两站复验](../records/f4-flutter-native-macos-detail-leave-2026-12-12.md) | 两站同编号帖子，根回帖、回复、轻回应、回答、正文编辑、根回帖编辑分别验证继续、放弃、提交和重进回读。该证据仅覆盖记录中的 macOS 候选 |

按[回归索引](../guide/regression-index.md)选择 `Radish.Api.Tests/HttpTest/` 下的 `Radish.Api.Forum.Core.http`、`Comment`、`Question`、`Poll`、`Lottery` 分册和 `Radish.Api.Community.http`。建议串联检查从发现页打开原帖、登录回复、重进读回、受限后从旧入口再次访问。脚本存在与上述分项记录都不能代替整条路径的实际执行。

## 相关文档

- [前端设计](../frontend/design.md)与[开放平台规划](./open-platform.md)分别说明宿主和扩展范围。
- [早期评估](./forum-assessment.md)、[首次重构](./forum-refactoring.md)、[2025 年 12 月日志](/changelog/2025-12)与 [M12-P0 验收清单](./community-m12-p0-acceptance.md)供追溯当时决策。
