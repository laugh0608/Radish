---
maintenance: living
---

# 个人圈子

## 定位

`/circle` 是登录用户的关系链复访入口，回答“我关注的人最近有什么动态”。

它不是公开发现页，也不是另一个论坛列表。当前复用 `UserFollow`、`UserBlock` 与 `Post` 数据，承接关注动态、我的关注和我的粉丝，并由统一关系策略裁剪不可互动用户。

## 职责分工

| 入口 | 职责 | 不承担 |
| --- | --- | --- |
| `/discover` | 公开发现、外链回流、SEO、分享、未登录阅读 | 我的关注流、粉丝列表、私域动态 |
| `/forum` | 帖子、评论、标签、分类、搜索、发布、回复、点赞、神评 / 沙发 | 按个人关系链组织长期复访 |
| `/circle` | 登录态关系链复访、关注动态、关注 / 粉丝列表、打开帖子和公开个人页 | 新内容对象、推荐算法、转发 / 引用、私信、联邦协议 |

同一篇帖子可以同时出现在 `发现`、`论坛` 和 `圈子`，但对象权威归属仍在 `论坛`。详情、评论、点赞、神评、搜索和分类规则不在 `圈子` 重新实现。

## URL 与登录边界

- 固定入口：`/circle`
- 支持查询参数：`tab=feed|following|followers`、`page=正整数`
- 默认路由：`/circle` 等价于 `tab=feed&page=1`
- 匿名访问：进入 OIDC 登录并保存 `/circle` 回流路径
- 公开 SEO：不进入 sitemap，不输出 public canonical / OpenGraph / JSON-LD
- 工作台边界：不使用 `/desktop?app=...` 表达圈子状态

`/circle` 属于纯 Web 登录态页面，但不属于 public content shell。入口识别应和 `/discover`、`/forum`、`/u/:identifier` 分开维护。

从 `/circle` 普通点击进入 `/forum/post/:postPublicId` 或 `/u/:userPublicId` 时，前端可写入一次性来源转交，让公开详情页或公开个人页显示“返回我的圈子”。该状态只服务当前标签页的返回语义，不进入公开 URL、canonical、分享链接、sitemap 或 JSON-LD。

<a id="circle-page-recovery"></a>

### 分页恢复与异步刷新

关注动态、关注和粉丝每页 10 条。页面按各列表的 `voTotal` 计算末页。关注和粉丝关系分页后还会过滤停用用户，当前页为空时仍要用总数判断是否越界。关注动态的帖子资格见[登录态内容分发](./forum-features.md#feed-visibility)。

- 有效页保留原分区和页码。页码越界时用 `replaceState` 修正当前历史记录，保留 `history.state`，在同一分区重读末页。总数归零时直接显示第一页空态。补读失败时从修正页重试。
- 关注或粉丝列表成功加载且本页为空时，按该列表的 `voTotal` 选择提示。总数为零时显示“暂无关注”或“暂无粉丝”。总数大于零时显示“本页暂无可见用户”，说明总数包含暂时无法显示的账号，保留当前页和可用的翻页入口。关系摘要不参与判断。
- 例如从第 2 页进入公开主页，取消关注后列表从 11 条减至 10 条。返回时先读取原页，再将地址改为 `/circle?tab=following` 并加载第一页。随后打开的详情使用修正后的来源。
- 切换分区、翻页、重试、浏览器前进后退、从往返缓存恢复或收到屏蔽关系变化通知时，只有最新请求可更新列表、摘要、错误和地址。慢摘要不阻塞列表。摘要失败时只保留同一账号和租户已确认的数值，并提示可能过期。没有既有数值时显示未知。换号、切换租户或退出时清空原视图。

## 页面信息结构

`/circle` 当前按“关系摘要 -> 当前 tab -> 内容列表”的顺序组织，不做营销页或公开发现页：

1. 公共头部：保留品牌、社区发现和工作台入口；圈子自身不再重复展示“我的圈子”主动作。
2. 关系摘要：展示我的关注数、粉丝数和当前入口说明，辅助用户判断这是登录态私域关系流。
3. 快捷动作：保留去论坛和我的状态两个相邻入口，不把发帖、推荐或私信放进首屏主动作。
4. 三个 tab：`feed` 展示关注动态，`following` 展示我的关注，`followers` 展示我的粉丝。
5. 内容列表：关注动态卡片展示标题、摘要、作者、时间、评论数和点赞数；关注 / 粉丝用户项展示头像、展示名、公开索引、互相关注标记和关注时间。

所有帖子和用户项都输出真实公开 `href`。普通点击会附带当前 `/circle` tab / page 的一次性来源返回；新开标签、复制链接、canonical 和分享仍只使用公开 URL。

## 多语言与内容边界

- 圈子标题、摘要、tab、空态、分页、关系标签和失败反馈属于系统词元，由 `radish.client` 的 `community` 中英文资源维护。
- 帖子标题、摘要、作者名、用户展示名和公开句柄属于用户内容，始终按原文展示，不做自动翻译。
- 日期、页码、关注数、粉丝数、评论数、点赞数和本页汇总按当前语言 locale 格式化；英文数量文案必须覆盖单复数。
- `UserFollow` API 失败通过稳定 HTTP status、`Code / MessageKey` 和结构化 `ApiResponseError` 消费，页面控制流不得依赖中文消息文本。

## 对象与接口

首批复用现有接口：

- `GET /api/v1/UserFollow/GetMyFollowingFeed`：关注动态
- `GET /api/v1/UserFollow/GetMyFollowing`：我的关注
- `GET /api/v1/UserFollow/GetMyFollowers`：我的粉丝
- `GET /api/v1/UserFollow/GetMySummary`：关系链汇总
- `POST /api/v1/UserBlock/Block`、`POST /api/v1/UserBlock/Unblock`：从公开主页建立或解除当前用户拥有的屏蔽
- `GET /api/v1/UserBlock/GetMine`：本人 `/me/blocked` 的屏蔽列表

对象标识规则：

- 帖子跳转优先使用 `Post.PublicId`，进入 `/forum/post/:postPublicId`
- 用户跳转优先使用 `User.PublicId`，进入 `/u/:userPublicId`
- `UserFollowUserVo` 必须输出 `VoPublicId`
- 旧 LongId 只作为兼容 fallback，不作为首选外部链接标识

## 当前实现

前端：

```text
frontend/radish.client/src/circle/
├── CircleEntry.tsx             # 圈子业务入口；顶层 BrowserAppRouter 统一承接 BootstrapGate
├── CircleApp.tsx               # 登录态、路由、数据加载与渲染
├── CircleApp.module.css        # 圈子页面样式
├── circleData.ts               # 请求失效、摘要与分页补读
├── circlePresentation.ts       # 关系列表空态、日期和数字本地化
└── circleRouteState.ts         # /circle 路由解析、页大小和末页计算
```

后端：

```text
Radish.Model/ViewModels/UserFollowVo.cs
Radish.Service/UserFollowService.cs
Radish.Api/Controllers/UserFollowController.cs
```

`UserFollowService` 会在关注 / 粉丝列表读取时补齐旧用户的 `PublicId`，并通过 `IUserInteractionPolicyService` 排除任一方向存在有效屏蔽的用户。关注写入、屏蔽写入和列表读取都以 Main 当前关系为准，不由前端拼接状态。

## 屏蔽与关系隔离

- `UserBlock` 是方向明确的私人关系，但任一方向存在有效记录时，双方的关注、关系流和关系型通知都进入对称隔离。
- 屏蔽与双方已有 `UserFollow` 软删除处于同一 Main 事务；解除屏蔽不会恢复任何一方关注，也不会恢复屏蔽前的 feed、通知或私信请求。
- `feed / following / followers`、关系摘要和关系推荐都排除任一方向屏蔽。屏蔽期间新关注请求使用稳定 `UserBlock.InteractionUnavailable` 拒绝。
- 屏蔽不删除公开主页、帖子或评论。执行者本人可以在 `/me/blocked` 查看方向和时间；目标用户及公共接口只得到通用不可互动状态，不能得知谁执行了屏蔽。
- 收到关系变更通知后，圈子重新读取摘要和列表，[公开主页](./user-block-relationship-isolation-design.md#profile-relationship)重新读取关注状态和动作能力。Back / Forward 或本地缓存不能恢复旧的可写状态。

## 维护约束

- 不新增 `CirclePost`、短动态、转发、引用或私信模型。
- 不在圈子页内重写帖子详情、评论、点赞、神评或分类搜索。
- 圈子只承接关注动态和关系列表。[登录态推荐、热门和最新](forum-features.md#feed-visibility)由 `UserFollow/GetMyDistributionFeed` 提供。[公开发现](discover-public-app.md#discover-feed-pagination)另用 `PublicDiscover/GetFeed`。
- 不直接实现 ActivityPub / WebFinger。若后续进入联邦方向，先单独评审对象标识、隐私边界和协议映射。
- 不把 `UserBlock` 合并进 `UserFollow`，也不在圈子页面另存屏蔽方向、理由或本地用户黑名单。
- Flutter 后续可承接同一关系链契约，但不要求复刻 Web 页面结构。

<a id="circle-live-relationships"></a>

## Web 关系链登录联验

2026-12-23 在 `00d453e6` 上用生产构建联通本机 HTTPS Gateway、Auth、API、通知 Hub 和隔离 SQLite。无头 Chromium 桌面 `1920×1080` 与移动 `390×844 @ DPR 3` 分用两个独立会话。两个种子账号从 `/circle?tab=following` 经 OIDC 登录回到原分区，各通过发帖接口发布一篇公开帖。关系操作用页面按钮发起，另用同一登录态读取接口并核对数据库。

| 操作 | 实测结果 |
| --- | --- |
| 互关、取消关注、重新关注 | 互关时双方各有 1 位关注和 1 位粉丝，关注动态各有对方的 1 篇帖子。两端分别取消关注后返回原分区，列表清空，对方的关注仍有效。帖子详情和公开主页均可返回圈子。 |
| 屏蔽 | 双向关注均软删除，双方摘要、关注、粉丝与动态归零。发起方另一标签页的圈子也清空。仅发起方的 `/me/blocked` 列出这段关系，对方重读主页只看到通用提示。 |
| [内容可见性](forum-features.md#feed-visibility) | 登录态最新、热门和推荐接口从各 2 篇变成各自的 1 篇。双方和独立访客仍能从公开主页读到对方的帖子详情。 |
| 解除屏蔽 | 两端分别操作成功，已屏蔽记录软删除。三类分发均恢复为 2 篇，关注和关注动态仍为空，双方可重新关注。 |
| 关注响应晚于屏蔽 | 两端各用 Chromium 暂停一次真实关注响应。确认服务端已关注，完成屏蔽和状态重读后再原样放行。回执携带的 1 位关注者未覆盖页面的 0 位，关注和发消息保持禁用。 |

**联验时复现的旧页面问题。** 两端分别保持对方主页打开，由另一账号正常屏蔽。通知到达前，旧页面点击“关注”或“发消息”，`UserFollow/Follow` 和 `DirectConversation/GetOrCreate` 均返回 HTTP 409 与 `UserBlock.InteractionUnavailable`。页面提示无法互动，仍可再次点击，私信还提示重试。没有新增有效关注或私信会话。新开同一主页立即禁用互动，旧页面收到通知后才自动重读。该现象无需延迟响应即可复现。

5 次屏蔽和 5 次解除对应的 10 个 Outbox 任务均成功。首次屏蔽约 34 秒后完成派发，两个会话随后自动请求 `GetFollowStatus`。后台按分钟派发，单次观测不代表延迟上限。

本轮仅在本机临时站点验证，浏览器限制外部资源请求。未覆盖生产账号、PostgreSQL 浏览器链路、移动真机和多页缩页。临时服务已停止，隔离数据与证书已清理。分页与失败注入的模拟验证单列如下。

### 互动拒绝修复后的复验

2027-01-01 在 `962a29dc` 上用两个独立 OIDC 登录会话复验。桌面和移动 Web 各通过两组通知前拒绝、两组成功响应迟到的场景。收到拒绝后页面立即停用互动并重读权限，无需等后台派发。参见[双账号实测](user-block-relationship-isolation-design.md#profile-denial-live)和[模拟异常回归](user-block-relationship-isolation-design.md#profile-interaction-denied)。

同一隔离站点另测正常操作。互关后，两端都能从关注、粉丝列表打开对方主页并返回原分区。任一方取消关注，另一方的关注仍有效。重新互关后，移动端屏蔽对方，两条关注均软删除。桌面端保持主页打开，未点互动按钮，收到 `UserInteractionChanged` 后自动重读一次并停用互动。解除后两端关注、粉丝列表仍为空。

连续导航时两个会话共用回环地址，曾触发 HTTP 429。保留默认限流，分时重跑上述正常操作通过。本次没有重测帖子分发，相关结论仍对应 `00d453e6`。

## 验证要点

2026-12-23 关系列表空态新增 3 项回归。在无头 Chromium 桌面 `1920×1080` 和移动 `390×844 @ DPR 3` 使用生产构建、模拟登录和模拟接口，复现了总数 11 条时第 2 页误报整表为空。修复后中英文均正确区分总数为零、单页无可见用户和跨页空页。翻页、总数归零、摘要失败或与列表总数不一致、列表失败重试均通过。未连接真实 Gateway 或数据库。

2026-12-23 新增 `circleData.test.ts` 9 项回归，覆盖连续缩页、合法空页、补读失败、来源返回、乱序响应与卸载失效。客户端 598 项测试通过。使用正式前端构建和模拟登录、模拟接口，在无头 Chromium 桌面 `1920×1080` 与移动 `390×844 @ DPR 3` 检查三个分区、帖子详情返回、公开主页取消关注和屏蔽后返回、浏览器后退、失败重试及延迟响应。往返缓存恢复通过模拟 `pageshow.persisted` 事件检查。未经过真实 Gateway、OIDC 或持久化关系写入。

- 匿名访问 `/circle` 后登录回流仍回到圈子页。
- `/circle?tab=following&page=2` 只保留合法 tab/page 参数。
- `/circle` 不被 `isPublicContentPathname` 识别为公开内容路由。
- 关注动态卡片进入 `/forum/post/:postPublicId`。
- 关注 / 粉丝用户进入 `/u/usr_...`。
- 从圈子进入公开帖子详情或公开个人页后，应能返回原来的圈子 tab/page；新开标签和复制链接仍只保留公开 URL。
- 公开主页 `/u/usr_...` 能被入口白名单识别并进入公开壳层。
- 中英文切换后，圈子日期、数字、结果数量与 UserFollow 失败反馈应跟随当前语言；用户内容保持原文。
- A 屏蔽 B 后双方关注立即消失，双方 feed / following / followers 均不再包含对方；解除后不会自动恢复。
- 目标用户只看到通用不可互动状态，本人 `/me/blocked` 才显示自己建立的屏蔽并允许解除。
- `radish.client` 构建、路由 / 回流测试、`UserFollow` 后端测试通过。
