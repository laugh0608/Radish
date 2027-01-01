---
maintenance: living
---

# API 说明索引

本文是 Radish 固定文档中的 API 手册入口，负责回答三个问题：

- 现在去哪看接口定义
- 当前接口遵循哪些通用约定
- 某个领域改动后，应该补哪份手工回归资产

本文不替代 Scalar / OpenAPI，也不替代专题 `.http` 脚本。

## 1. 当前权威来源

### 在线接口定义

- Scalar UI：`https://localhost:5000/scalar`
- OpenAPI JSON `https://localhost:5000/openapi/v1.json`

### 仓库内手工回归资产

- 目录：`Radish.Api.Tests/HttpTest`
- 使用说明：`Radish.Api.Tests/HttpTest/README.md`

如果你要确认“接口今天到底长什么样”，优先顺序建议是：

1. 先看 Scalar / OpenAPI
2. 再看对应 `.http` 脚本是否已覆盖回归入口
3. 需要更细专题说明时，再看对应 `guide/` 或 `features/` 文档

## 2. 通用接口约定

### 路径与版本

- 当前采用 **URL 路径版本控制**
- 常见格式：`/api/v{version}/{Controller}/{Action}`
- 当前发布的接口文档为 `v1`。示例可使用匿名读取 `GET /api/v1/Category/GetTopCategories`。新增版本前先核对[开发规范](/architecture/specifications)和实际注册的 OpenAPI 文档。

### 认证方式

- 前端与交互式文档默认走 OIDC / Bearer Token
- 本地调试时可通过 `Radish.Api.AuthFlow.http` 或 Scalar OAuth 完成授权

### 通用响应壳

后端统一响应结构以 `MessageModel<T>` 为准，前端通常映射为：

```json
{
  "isSuccess": true,
  "statusCode": 200,
  "messageInfo": "操作成功",
  "responseData": {}
}
```

### 错误与异常契约

- `MessageModel<T>` 的 `statusCode` 必须与真实 HTTP 状态保持一致；前端不得只根据响应体中的成功字段判断网络结果。
- `BusinessException` 由全局 `ApiExceptionHandler` 转换为稳定的 HTTP 状态、错误码、`messageKey` 和用户可读消息。
- 未知异常统一返回 `500 + UnexpectedError`，响应中不暴露原始 `ex.Message`、堆栈、SQL 或内部路径。
- API 错误响应的 `traceId` 和 `X-Correlation-ID` 用于用户反馈。全局处理器成功写入 5xx 后，有效反馈 ID 同时记入 `http.failed` 的 `requestId`。分布式 W3C `traceId` 独立，受权查询随 L4 交付。[关联字段契约](../features/unified-logging-contract.md#l2-diagnostic-output-boundaries)
- 全局异常中间件只处理尚未开始写入、且属于 `MessageModel` API 的响应；非 API 响应或已经开始传输的异常重新抛给 ASP.NET Core，不能被吞掉或伪装为成功。
- Controller 可返回业务失败，但必须同步真实 HTTP 状态；不要依赖统一异常处理器修正错误的 Controller 状态码。

前端 `@radish/http` 会保留真实 HTTP 状态、解析历史 HTTP 200 失败体，并对错误对象中的 token、密码、cookie、authorization 等字段脱敏。页面应使用统一客户端和错误解析，不自行拼接 `fetch` 异常协议。

### 分页壳

分页接口通常返回：

```json
{
  "page": 1,
  "pageSize": 20,
  "dataCount": 100,
  "pageCount": 5,
  "data": []
}
```

### 媒体资源口径

- 附件公开资源统一走 `/_assets/attachments/{id}`
- 缩略图统一走 `/_assets/attachments/{id}/thumbnail`
- 正文中的资源引用协议统一为 `attachment://{id}`

### 外部 ID 字符串安全

- 服务端内部仍可使用 Snowflake `long` 主键。
- API 响应、通知结构化 `NotificationTargetVo`、公开路由、深链参数、Console 查询参数和 Flutter handoff 中的外部对象 ID，前端都应按字符串消费；旧通知接口中的 `extData` 仅作兼容字段，不再作为正式 Web 分类或跳转真值。
- JavaScript / TypeScript 侧禁止把用户 ID、帖子 ID、评论 ID、订单 ID、商品 ID、通知 ID、角色 ID、资源 ID、API 模块 ID 等外部 long 标识提前转成 `number`。
- Dart / Flutter 侧也应优先把外部对象 ID 建模为 `String`，只有分页、数量、金额、排序权重和枚举状态等真实数值进入 `int`。
- 需要正式切换 `PublicId` 的对象按 [ID 与联邦路线图](/architecture/id-and-federation-roadmap) 推进；当前要求先保证仍暴露的 LongId 字符串安全。
- 当前已进入 PublicId 首批的对象：
  - `Post.PublicId`：公开 forum 详情、分享、canonical、通知和回流优先使用。
  - 公开主页、榜单用户跳转及主页的帖子、评论和统计查询优先使用 `User.PublicId`。关注与私聊仍按接口要求传递内部用户 ID 字符串，详见[用户身份语义](../architecture/user-identity-semantics.md#profile-identifiers)。
- 用户公开展示不使用登录名或邮箱。公开页面、公开榜单、提及搜索和关系链结果优先展示 `DisplayName#PublicIndex` 派生出的 `DisplayHandle`；`PublicIndex` 只用于展示、搜索和人工辨识，不替代 `PublicId` 作为公开路由主键。

## 3. 当前模块索引

下面的分组优先按“手工回归入口”组织，而不是按 Controller 逐个展开。

### 认证与基础

- `Radish.Api.AuthFlow.http`
- `Radish.Api.Smoke.http`
- `Radish.Api.Tenant.http`

用途：

- 获取访问令牌
- 做最小链路验证
- 验证租户相关接口与上下文
- 读取和更新当前登录用户基础个人资料：`User/GetMyProfile`、`User/UpdateMyProfile`

### 社区与论坛

- `Radish.Api.Community.http`
- `Radish.Api.Forum.Core.http`
- `Radish.Api.Forum.Comment.http`
- `Radish.Api.Forum.Poll.http`
- `Radish.Api.Forum.Question.http`
- `Radish.Api.Forum.Lottery.http`

对应范围：

- [公开发现](../features/discover-public-app.md#discover-feed-pagination)的 `PublicDiscover/GetFeed` 按时间和游标续读。待解决优先问答进入 `Post/GetList`，排序为 `pending`，仍保留已解决问题。
- [登录态分发](../features/forum-features.md#feed-visibility)使用 `UserFollow/GetMyFollowingFeed` 与 `UserFollow/GetMyDistributionFeed`。禁用帖不计入总数，热门与推荐在截取候选前排除双向屏蔽作者。
- 帖子 / 评论
- 投票 / 问答 / 抽奖
- 公开与登录态下的核心论坛接口

### 用户与个人中心

- `Radish.Api.User.Profile.http`

对应范围：

- 当前用户资料
- 公开资料：`User/GetPublicProfile` 的 `identifier` 支持 `usr_...` PublicId 与旧 LongId 字符串双读，返回 `UserPublicProfileVo.VoPublicId / VoPublicIndex / VoDisplayName / VoDisplayHandle / VoUserId`，以及只读安全投影 `VoCurrentLevel / VoCurrentLevelName`；不返回经验、进度、排名或冻结状态
- 公开资料内容使用 `User/GetPublicUserStats`、`Post/GetPublicUserPosts` 和 `Comment/GetPublicUserComments`。三者均通过 `identifier` 查询，优先使用公开 ID，不从 `VoUserId` 拼接这三类内容请求。登录后的关系操作另按现有接口传入目标用户 ID。
- 当前用户资料：`User/GetMyProfile` 返回 `VoPublicId / VoPublicIndex / VoDisplayHandle`，同时保留本人可见的 `VoUserName / VoUserEmail`
- 提及搜索：`User/SearchForMention` 只面向登录态用户，搜索范围限定为 `DisplayName`、`PublicIndex`、完整 `DisplayName#PublicIndex` 或 `PublicId`；不得把 `LoginName`、`Email` 或内部 `Id` 做普通用户公开搜索字段
- 我的浏览历史 / 最近访问

Console 用户详情另提供 `PUT /api/v1/User/DisableAccount/{id}`。操作者须同时具备 `console.users.view` 与 `console.users.disable`，对同租户内可停用的账号提交 `reason`（必填，最多 500 字符）。主库提交后，`voWebSessionRevocation` 表示普通 Web 会话撤销进度，取值为 `Completed`、`Pending` 或 `NeedsAttention`。重新打开详情可从 `GetUserById` 读取最新进度。[停用命令](https://github.com/RadishIntelligence/Radish/blob/dev/src/Radish.Api/Controllers/UserController.cs) · [范围与验收](../features/auth-session-overnight-recovery-plan.md#web-account-disable-proposal)

### 文档与 Wiki

- `Radish.Api.Wiki.http`

文档接口当前仍由 `WikiController` 承载，外部产品口径统一称为“文档”。入口职责按 [文档系统](/guide/document-system) 拆分，用户操作与冲突恢复见 [作者协作使用说明](/guide/docs-author-collaboration)：

- 公开 `/docs` 使用只读读取接口：
  - `Wiki/GetTree`
  - `Wiki/GetList`
  - `Wiki/GetBySlug/{slug}`
  - `Wiki/GetById/{id}`
- 正式 Web 作者入口面向登录用户，所有写入统一经过作者草稿、协作与审核契约：
  - `Wiki/AuthorGetList`：使用 `scope=all|owned|collaborating`、`draftStage=all|editable|submitted|terminal|none` 与 `pageIndex / pageSize` 执行数据库权威筛选和稳定分页；未知词元返回 `Wiki.AuthorListQueryInvalid`
  - `Wiki/AuthorGetById/{documentId}`
  - `Wiki/AuthorGetRevisionHistory/{documentId}`
  - `Wiki/AuthorGetRevisionDetail/{revisionId}`
  - `Wiki/AuthorCreate`
  - `Wiki/AuthorStartDraft/{documentId}`
  - `Wiki/AuthorSaveDraft/{draftId}`
  - `Wiki/AuthorSubmitDraft/{draftId}`
  - `Wiki/AuthorWithdrawDraft/{draftId}`
  - `Wiki/AuthorGetCollaborators/{documentId}`
  - `Wiki/AuthorInviteCollaborator/{documentId}`
  - `Wiki/AuthorRespondInvitation/{collaboratorId}`
  - `Wiki/AuthorRemoveCollaborator/{collaboratorId}`
- Console `/documents` 使用治理接口：
  - `Wiki/AdminGetReviewQueue`
  - `Wiki/AdminGetDraftById/{draftId}`
  - `Wiki/AdminReviewDraft/{draftId}`
  - `Wiki/AdminGetList`
  - `Wiki/AdminGetTree`
  - `Wiki/AdminGetById/{id}`
  - `Wiki/Publish/{id}`
  - `Wiki/Unpublish/{id}`
  - `Wiki/Archive/{id}`
  - `Wiki/Delete/{id}`
  - `Wiki/Restore/{id}`
  - `Wiki/UpdateAccessPolicy/{id}`
  - `Wiki/Rollback/{revisionId}`
  - `Wiki/ImportMarkdown`
  - `Wiki/ExportMarkdown/{id}`

权限边界：

- 公开读取接口允许匿名进入，但服务端按文档状态、删除状态、可见性、登录态和角色过滤结果。
- 作者入口不依赖 `console.docs.create` 或 `console.docs.edit`；LongId 在 `@radish/http/wiki-authoring-contract` 中保持字符串，保存与审核分别提交草稿 / 正文期望版本，旧 `Wiki/Create / Update` HTTP 写入口不得恢复。
- Wiki 上传统一使用 `BusinessType=Wiki` 且默认私有。正文与封面引用在文档、草稿或 Revision 事务内同步到 `WikiAttachmentReference`；读取、下载和临时令牌消费都按当前文档 / 草稿 ACL 动态授权，上传者或 `System / Admin` 身份不能绕过 Wiki 关系。
- Markdown 中的新附件引用使用 `attachment://{id}`。未绑定附件只允许上传者读取；公开正文、作者草稿和历史 Revision 分别按各自有效引用与当前权限读取，删除、失权或访问策略变化后不能继续依赖旧 URL 或 token。
- Console 治理接口必须走 `console.docs.*` 权限映射，权限覆盖见 [Console 权限覆盖矩阵](/guide/console-permission-coverage-matrix)。
- 固定文档 `SourceType=builtin` 只读，不允许通过作者入口或 Console 回写仓库 `Docs/` 源文件。

### 内容治理

- 用户举报与结果：
  - `POST ContentModeration/Report`：返回举报公开标识和精简收件状态
  - `GET ContentModeration/GetMyReports`
  - `GET ContentModeration/GetMyReport/{reportPublicId}`
  - `GET ContentModeration/GetMyModerationStatus`
  - `GET ContentModeration/GetMyPublishPermission`
  - `GET ContentModeration/GetMyAppealableDecisions`
  - `GET ContentModeration/GetMyAppeals / GetMyAppeal/{appealPublicId}`
  - `POST ContentModeration/SubmitAppeal / WithdrawAppeal`
- Console 案件工作台：
  - `GetCaseQueue / GetCase/{casePublicId} / GetCaseEvents` 使用 `console.moderation.view`
  - `CaptureEvidence / ReviewCase` 使用 `console.moderation.review`；`ReviewCase` 携带用户动作时还要求 `console.moderation.action`
  - `ApplyCorrectiveAction` 使用 `console.moderation.action`
- Console 申诉工作台：
  - `GetAppealQueue` 使用 `console.moderation.view`，只返回调度摘要
  - `GetAppeal / GetAppealEvents / StartAppealReview / CaptureAppealEvidence / ReviewAppeal` 使用 `console.moderation.appeal`
  - `ExecuteAppealRelief` 使用 `console.moderation.action`
- 旧 `GetReviewQueue / Review / ApplyUserAction / GetActionLogs` 已在正式页面迁移后移除；不得恢复旧举报单或以 `IsActive` 动作流水作为当前状态真相源。
- LongId 在 HTTP / TypeScript 边界保持字符串；案件、举报、申诉和动作写入使用版本与 `operationKey` 保护，稳定 `Code / MessageKey` 处理冲突、资格变化和目标失效。
- 手工回归入口：`Radish.Api.Tests/HttpTest/Radish.Api.Community.http`、`Radish.Api.ContentModeration.Appeal.http`；系统说明见[内容治理系统说明](/guide/content-moderation)。

### 用户屏蔽与关系互动

- `Radish.Api.UserBlock.http`
- `POST UserBlock/Block`：以目标 `usr_...` PublicId 和 8–160 字符 `operationKey` 建立屏蔽；同键同参数幂等回放，同键异参冲突。
- `POST UserBlock/Unblock`：只解除当前用户自己建立的方向关系；不恢复关注、Direct 请求、历史通知或其他关系状态。
- `GET UserBlock/GetMine?pageIndex=&pageSize=`：只返回当前用户主动屏蔽的用户，不提供“谁屏蔽了我”查询。
- `UserFollow/GetFollowStatus?targetUserId=` 读取当前关系和互动能力。关注和发起私聊用字符串形式的内部用户 ID，屏蔽操作用公开 ID。公开主页收到 `UserBlock.InteractionUnavailable` 后重读关系，其他冲突按各自的业务码处理。[双账号复验](public-navigation-regression.md#profile-denial-check)

`UserBlock` 是 Main 库唯一真相源。任一方向存在有效屏蔽时，关注、圈子关系流、Direct 请求与发送、Reaction、Pin、阅读回执及关系型通知统一按服务端 `IUserInteractionPolicyService` 阻断或裁剪；公开资料和原本公开的论坛内容不会因此删除。旧 `DirectConversation/Block/{channelId}` 与 `Unblock/{channelId}` 只作为迁移兼容转发，新消费者使用 UserBlock API。前端统一从 `@radish/http` 消费 `user-block-contract.ts` 导出的契约；目标用户只接收通用 `UserBlock.InteractionUnavailable`，不能由响应推断屏蔽方向。

### 公开榜单

公开榜单以 Scalar / OpenAPI 和 [排行榜系统](/features/leaderboard) 为准。当前重点接口包括：

- `Leaderboard/GetLeaderboard`
- `Leaderboard/GetTypes`
- `Leaderboard/GetMyRank`

用户类榜单项同时返回内部用户 ID 和公开用户 ID：

- `voUserId`：内部 LongId 字符串，继续用于需要内部用户 ID 的接口。
- `voUserPublicId`：`usr_...` 公开标识，公开主页跳转与分享优先使用。
- `voUserPublicIndex / voUserDisplayName / voUserDisplayHandle`：公开展示与人工辨识字段，页面展示优先使用 `voUserDisplayHandle`，不要回显登录名或邮箱。

### 电子宠物

电子宠物接口以 Scalar / OpenAPI 和 [Radish 电子宠物系统说明](/guide/radish-pet-system) 为准；长期边界与后续阶段另见[开发计划](/features/radish-pet-roadmap)。当前 `PetController` 全部需要登录态 `Client` 授权，使用当前用户身份定位自己的宠物：

- `GET /api/v1/Pet/GetMy`：读取当前用户宠物状态；未领取时返回明确空态，不隐式创建宠物。
- `POST /api/v1/Pet/Claim`：领取默认宠物；同一用户重复领取返回已有宠物，不创建多只宠物。
- `PUT /api/v1/Pet/UpdateProfile`：更新宠物名称或公开展示开关；当前不处理装饰购买或经济消耗。
- `POST /api/v1/Pet/Care`：执行 `feed / clean / play / rest` 四类照顾动作；服务端校验幂等键、每日次数、冷却、状态上下限和成长阶段。
- `GET /api/v1/Pet/GetLogs`：查询当前用户宠物状态流水；未领取时返回分页空态。

`PetProfileVo` 会返回宠物 `VoPublicId`、名称、形态、成长阶段、心情、饱食度、清洁度、精力、成长值、公开展示开关、最后照顾时间和 `VoCareActions`。前端只展示动作可用性与反馈，不计算最终状态；状态变化以服务端返回和 `PetStatLogVo` 为准。

Pet 高频失败使用稳定 `Pet.*` Code 与 `error.pet.*` MessageKey；Client 通过 `ApiResponseError` 保留 status、Code、MessageKey 和 TraceId，不匹配中英文消息决定未领取、次数耗尽或冷却状态。成长阶段、心情和动作展示只读取稳定字段，宠物名称保持用户原文。

公开宠物名片复用匿名 `GET /api/v1/User/GetPublicProfile?identifier=...`：响应中的可空 `voPet` 只包含宠物 PublicId、名称、物种 / 形态键、成长阶段、心情和可空安全装扮摘要。服务端使用已解析用户的内部身份与租户查询，不接受客户端提交宠物 LongId 或租户；未公开、未领取、软删除、跨租户与非法展示键统一返回 `voPet: null`。

### 附件与上传

- `Radish.Api.Attachment.Upload.http`
- `Radish.Api.Attachment.Manage.http`
- `Radish.Api.Attachment.Guardrail.http`
- `Radish.Api.Attachment.Chunk.http`
- `Radish.Api.Attachment.Token.http`

Wiki 附件的上传、正文 / 封面绑定和受控资源读取示例同时收录在 `Radish.Api.Wiki.http`。令牌不是 ACL 快照：创建、列表、撤销和消费都要重新检查当前 Wiki 管理或读取权限；公开性、协作者关系或文档状态变化会立即影响后续访问。

### 限流与边界能力

- `Radish.Api.RateLimit.Core.http`
- `Radish.Api.RateLimit.Policy.http`
- `Radish.Api.RateLimit.Edge.http`

### 商城与交易

商城购买 / 订单 / 背包接口以 Scalar / OpenAPI 与商城说明文档为准。当前重点接口包括：

- `Shop/CheckCanBuy/{productId}`
- `Shop/Purchase`
- `Shop/GetMyOrders`
- `Shop/GetOrder/{orderId}`
- `Shop/GetProductReviews/{productId}`
- `Shop/GetMyProductReview/{productId}`
- `Shop/UpsertProductReview/{productId}`
- `Shop/DeleteProductReview/{reviewId}`
- `Shop/GetMyBenefits`
- `Shop/GetMyInventory`
- `Shop/AdminGetOrders`
- `Coin/AdminGetTransactions`

管理端购买排障当前依赖订单与胡萝卜流水的业务上下文关联：商城购买扣款流水使用 `transactionType=CONSUME`、`businessType=Order`、`businessId=OrderId`，Console 可从订单详情跳转到上述筛选结果。

商品评价公开读取返回数据库聚合的综合评分、五星分布与稳定分页；本人写入只允许 Completed 购买者，按用户 / 商品唯一关系和 `ExpectedVersion` CAS 更新。`ProductReview` 继续复用内容治理 / 申诉链路，不新增 Console 权限或独立评价后台。

### 聊天

聊天接口以 `Radish.Api.Chat.http`、Scalar 和 [聊天室系统设计](/features/chat-system) 为准，主要分为：

- 频道与会话：`Channel/GetList`、`Channel/GetDetail`、`DirectConversation/*`；
- 历史与定位：`ChannelMessage/GetHistory`、`ChannelMessage/GetMessageWindow`、`ChannelMessage/Search`；
- 消息写入：`ChannelMessage/Send`、`ChannelMessage/Recall/{id}`；
- 消息回应：`ChannelMessageReaction/GetStates`、`ChannelMessageReaction/Set`；
- 消息置顶：`ChannelMessagePin/GetState`、`ChannelMessagePin/Set`；
- 已读与回执：`ChannelReadState/Advance`、`ChannelReadReceipt/GetSummaries`、`ChannelReadReceipt/GetReaders`。

所有 Chat `long / long?` 标识在 HTTP 与 Hub 边界按字符串消费。搜索、回应、置顶和回执类型由 `@radish/http` 导出；正式前端不得自行封装 fetch，也不得用客户端频道白名单、角色名称或在线状态替代服务端 ACL。

### 其他专题

- `Radish.Api.Chat.http`
- `Radish.Api.Coin.http`
- `Radish.Api.CommentHighlight.http`
- `Radish.Api.Experience.http`
- `Radish.Api.Sticker.http`
- `Radish.Api.Wiki.http`

## 4. 当前已独立成文的 API 专题

目前 `Docs/` 中已经明确以“API 文档”名义维护的专题并不多，现有代表页包括：

- [通知系统 API 文档](/guide/notification-api)

这说明当前仓库的 API 说明更多依赖于：

- Scalar / OpenAPI 自动文档
- `.http` 回归脚本
- 少量高复杂度模块的专题文档

如果后续某个领域接口明显膨胀，建议新增 `guide/<domain>-api.md` 作为模块级手册，而不是继续把信息散落到回归记录里。

## 5. 新增或修改接口时应同步什么

至少同步以下三类资产：

1. Controller / DTO / OpenAPI 注释与实际实现
2. 对应 `.http` 脚本或可替代的手工回归入口
3. 如果改动影响外部协作理解，再补模块级说明文档

## 相关文档

- [鉴权与授权指南](/guide/authentication)
- [Gateway 服务网关](/guide/gateway)
- [前端 API 客户端使用指南](/frontend/api-client)
- [验证基线](/guide/validation-baseline)
