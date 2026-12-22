---
maintenance: living
---

# 私域与作者态 Web 工作流设计说明

> 日期：2026-06-25（Asia/Shanghai）
>
> 更新：2026-06-28（Asia/Shanghai）：设计源已按 `F02` 公共壳层契约二次重构为 `P01-P30`，旧模板化页面已替换为真实路由驱动的 PC / mobile 页面族；当时按 private header 与移动 tab 补齐移动端单任务页面，并提高 `P18 / P20` Docs 作者态和 `P21-P30` 移动页的信息密度。E8 后当前正式 Web 全局导航以共享基座最新口径为准。
>
> 更新：2026-06-28（Asia/Shanghai）：`P3-12-D8` 已开始将共享壳层和状态槽落到 `radish.client`，私域复访页与作者态页已进入首批共享结构对齐；私域 / 作者态真实数据面和移动单列任务流随后由 `P3-12-D9-D13` 承接完成。
>
> 更新：2026-06-29（Asia/Shanghai）：`P3-12-D9-D13` 已完成 `radish.client` 私域 / 作者态第二批视觉实现、静态收口和 Gateway PC / mobile 成组验收；资产、订单、背包、通知、消息、圈子、宠物、论坛作者态和 Docs 作者态已按本说明完成首轮视觉代码对齐。
>
> 更新：2026-06-30（Asia/Shanghai）：D36+ 将复核 `P01-P30` 与 `radish.client` 私域 / 作者态真实路由族的差距矩阵，D9-D13 仍按首轮视觉代码对齐理解，不直接等同于 UI 专题完成。
>
> 更新：2026-07-01（Asia/Shanghai）：D38 已确认公开聊天室后置评审；`/messages` 继续作为登录态消息 / 会话复访入口，不承接公开聊天室路由。
>
> 更新：2026-07-01（Asia/Shanghai）：D41 已完成页面开发缺口源码核对；Docs 作者库对内置或已删除文档展示只读原因，避免把不可编辑数据态误判为 `/docs/edit/:id` 路由缺失。
>
> 更新：2026-07-02（Asia/Shanghai）：D51 已完成 `radish.client` 私域 / 作者态移动任务流 UI 对齐首批，覆盖资产、订单 / 背包、通知、消息、圈子、宠物和 Docs 作者态移动摘要与任务列表密度；该结论不等同于 `P01-P30` 已完成 Pencil 真实页面逐页验收。
>
> 更新：2026-07-02（Asia/Shanghai）：Docs 作者态编辑页和修订页已补公开阅读真实链接，编辑页“修订记录”使用作者台内部导航；目录异步刷新不得重置当前编辑器草稿。
>
> 更新：2026-07-04（Asia/Shanghai）：D54 已通过 Pencil MCP 读取 `private-web-workflows.pen` 并抽查 `P22 / P23`，收紧 `/me` 移动个人状态入口、摘要卡和内容 tab 密度；随后使用 Gateway 补齐 PC `1920x1080` 与移动 `390x844` CSS 视口真实页面复核，未命中新的私域 / 作者态阻断。
>
> 更新：2026-07-04（Asia/Shanghai）：D62 已通过 Pencil MCP 抽查 `P01 / P21`，首批将 `/workbench` 从 summary + 功能卡片推进为继续处理队列、私域状态 rail 和正式 private 移动底栏承接；未新增 API、权限、数据库结构、路由语义或提交载荷。
>
> 更新：2026-07-05（Asia/Shanghai）：D62 已继续完成 `/me` 内容历史复访组、资产 / 订单 / 背包、通知 / 消息、圈子 / 宠物、论坛 / Docs 作者页面族首批实现；E3-B/E3-C 已把 `/workbench` 和 `/notifications` 推进为社区活动中心与通知行动队列；E4-A 已在 `/legal` 与 `/me` 复用隐私与安全边界提示。
>
> 更新：2026-07-06（Asia/Shanghai）：E5-A 已补私域可恢复错误反馈：Workbench 活动同步失败进入继续处理队列，资产 / 订单 / 背包加载失败提供重试与复制诊断，聊天失败消息保留本地并可复制诊断，通知目标缺失不伪跳转并可复制上下文。
>
> 更新：2026-07-18（Asia/Shanghai）：一对一私聊批次 C 已把 `P13 / P27` 扩展为 PC 请求、归档 / 阻断与移动列表 / 请求详情状态，正式 Web 由公开个人页进入 `/messages`，移动端保持列表与详情两级任务流。
>
> 更新：2026-07-18（Asia/Shanghai）：F4-B-C 已把 `P12 / P26` 更新为权威通知分组、分类摘要、触发者、聚合、未读筛选和新通知提示，并新增 `P12B / P26B / P26C` 覆盖偏好、空态、加载、错误、cursor 过期、离线恢复、长文本与目标失效。
>
> 更新：2026-07-18（Asia/Shanghai）：一对一私聊与通知中心深化均已完成 A-D 批次成组验收；当时交接给 F4-C 聊天历史搜索。其后搜索、Reaction、置顶与回执的交付依据见[聊天总入口](../features/chat-app-index.md)。
>
> 更新：2026-07-08（Asia/Shanghai）：E8 首日已把 `radish.client` public / private 主导航统一为 PC `发现 / 论坛 / 聊天 / 更多` + 右侧 `通知 / 账号`，移动底栏统一为 `发现 / 论坛 / 聊天 / 更多 / 我的`；私域 / 作者态页面不再维护独立全局底栏。
>
> 更新：2026-07-20（Asia/Shanghai）：F4-G 已把 `P18 / P19 / P20` 更新为 Owner / Collaborator、共享工作草稿、审核状态、冲突恢复和正式 Revision 边界，并补齐同结构 mobile 作者任务流；普通作者不再直接写正式正文或执行发布。
>
> 更新：2026-07-25（Asia/Shanghai）：F4-J-C 已新增 `P33 / P34` 本人决定与申诉 PC / mobile 画板，并落地 `/me/appeals`。页面保留历史决定回看、申诉资格、本人陈述、撤回、公开结果和处置纠正状态；内部备注、治理证据和管理员事件不进入本人视图。
>
> 更新：2026-07-25（Asia/Shanghai）：F4-K-C 已新增 `P13C / P27C` Direct 关系只读、`P14B / P28B` 圈子权威刷新和 `P35 / P36` `/me/blocked` PC / mobile 画板；页面只消费服务端能力与关系版本失效，不在本地推断屏蔽方向。
>
> 更新：2026-08-08（Asia/Shanghai）：`R1-A01` 已完成设计前代码事实、能力覆盖门禁修复与静态验收，正式代表锚点固定为 `/docs/edit/:id` 的普通 Owner 共享草稿；Author Revision 读取、终态审核证据、写响应证据与 Apply 基准版本 CAS 已闭合，不由 Pencil 暗中扩写。移动壳层继续服从共享 `WebShellHeader`，不恢复历史 Private 专属底栏。
>
> 更新：2026-08-08（Asia/Shanghai）：Pencil 被占用期间临时完成 `R1-W01` readiness，并按后续授权闭合举报 ACL / LongId、失败重试幂等和历史错误契约，详见[审计记录](/records/f4-r-r1-w01-messages-readiness-audit-2026-08-08)与[修复记录](/records/f4-r-r1-w01-messages-capability-gate-implementation-2026-08-08)。该准备不抢占 `R1-A01`，也不提前制作 W01 画板。
>
> 更新：2026-08-08（Asia/Shanghai）：`R1-A01` 随后完成 PC / mobile 正式代表设计、Author 编辑任务面实现与 Gateway 验收；`R1-W01` 完成 PC / mobile 正式代表设计、连续消息工作区实现与 Gateway 验收。两者均继续复用正式 Web 壳层和既有服务契约，旧 `P01-P30` 不恢复为活动设计源。
>
> 状态：设计源 `P01-P30`、治理申诉 `P33 / P34` 与 Docs 作者协作扩展已完成对应代码实现；Private / Author 已有 `R1-A01 / R1-W01` 评审记录，后续新增能力继续复用现有正式 Web 页面族，不拆第二套移动或 WebOS 状态模型

## 设计源

```text
Docs/frontend/design-sources/radish-web-family-ui-v1.pen
```

Private / Author 沿用 `R1-W01 / R1-A01` 与 `R2-W02 / R2-A02` 已确认的结构。上述基准与旧 `private-web-workflows.pen` 均只读留档。下表记录其历史画板与既有功能边界，不再作为后续修改入口。

画板：

| 画板 | 职责 |
| --- | --- |
| `P01 - Workbench Route Map` | `/workbench` 正式 Web 功能地图、继续处理队列和 WebOS 历史入口边界 |
| `P02 - Me Overview Dashboard` | `/me` 个人状态、公开身份、经验、资产摘要、宠物摘要和最近复访 |
| `P03 - My Content Tabs` | `/me/content` 帖子、评论、轻回应 tab 和选中内容预览 |
| `P04 - Browse History` | `/me/history` 浏览历史、公开详情来源返回和复访决策 |
| `P05 - Attachment Browser` | `/me/attachments` 按业务归属浏览头像、帖子、评论和文档附件 |
| `P06 - Experience Ledger` | `/me/experience` 等级进度、经验来源和经验流水 |
| `P07 - Assets Overview` | `/me/assets` 胡萝卜余额、近期流水和资产入口 |
| `P08 - Asset Transactions` | `/me/assets/transactions` 资产流水筛选、表格和选中流水详情 |
| `P09 - Orders List` | `/shop/orders` 订单状态分组、购买后回流和订单详情入口 |
| `P10 - Order Detail` | `/shop/order/:orderId` 支付、权益发放、商品回看和背包回流 |
| `P11 - Inventory Benefits` | `/shop/inventory` 背包权益、来源订单、激活 / 停用 / 使用入口 |
| `P12 / P12B - Notifications Center` | `/notifications` 权威分组、分类 / 未读筛选、聚合触发者、偏好与恢复状态 |
| `P13 / P13B / P13C - Messages Workspace` | `/messages` 当前 / 已归档列表、请求动作、关系只读状态、聊天正文和用户上下文 |
| `P14 / P14B - Circle Feed` | `/circle` 关注动态、正在关注、关注者、关系版本权威刷新和公开详情来源返回 |
| `P15 - Pet Care` | `/pet` 宠物档案、基础照护动作、状态条和变化流水 |
| `P16 - Forum Compose` | `/forum/compose` 论坛发帖编辑器、分类 / 标签、发布检查和提交反馈 |
| `P17 - Forum Edit History` | `/forum/post/:id?intent=answer|edit|history` 作者编辑、问答回答和编辑历史 |
| `P18 - Docs Mine / Authoritative Drafts` | `/docs/mine` 的 Owner / Invitee / Editor 文档库、草稿与审核状态及服务端允许动作 |
| `P19 - Docs Shared Draft / Conflict` | `/docs/compose`、`/docs/edit/:id` 的共享草稿、邀请、CAS 保存、提交 / 撤回和冲突恢复 |
| `P20 - Docs Revisions` | `/docs/revisions/:id` 已批准正式版本、只读预览和差异回看；不混入工作草稿保存历史 |
| `P21 - Mobile Workbench` | 移动端 `/workbench`，正式 Web 功能地图和今日队列 |
| `P22 - Mobile Me` | 移动端 `/me`，个人状态、经验、资产摘要和我的入口 |
| `P23 - Mobile Content History` | 移动端 `/me/content`、`/me/history`、`/me/attachments` 的复访任务 |
| `P24 - Mobile Assets Ledger` | 移动端 `/me/assets`、`/me/assets/transactions`，余额和近期流水 |
| `P25 - Mobile Orders Inventory` | 移动端 `/shop/orders`、`/shop/order/:id`、`/shop/inventory` 订单背包任务 |
| `P26 / P26B / P26C - Mobile Notifications` | 移动端 `/notifications`，权威摘要、分组目标、恢复状态和通知偏好 |
| `P27 / P27B / P27C - Mobile Messages` | 移动端 `/messages` 会话列表、独立请求详情、关系只读、返回和受限输入 |
| `P28 / P28B - Mobile Circle` | 移动端 `/circle` 关系版本变化后的服务端权威重排与裁剪 |
| `P28 - Mobile Circle` | 移动端 `/circle`，关注动态和关系链 |
| `P29 - Mobile Pet` | 移动端 `/pet`，宠物状态、照护动作和状态流水 |
| `P30 - Mobile Author` | 移动端 `/forum/compose`、`/docs/mine`、`/docs/edit/:id` 的继续创作入口 |
| `P33 - My Decisions and Appeals / Desktop` | `/me/appeals` 本人决定、申诉资格、陈述提交、撤回、结果与纠正状态 |
| `P34 - Mobile My Decisions and Appeals` | 移动端 `/me/appeals` 决定列表、申诉详情与受限动作单列流程 |
| `P35 / P36 - My Blocked Users` | `/me/blocked` PC / mobile 本人屏蔽列表、分页、空态、失败重试和解除确认 |

## 目标

- 让登录态私域与作者态在正式 Web 中形成统一、可复访的工作流。
- 把 `/workbench`、`/me`、资产 / 订单、通知 / 消息、圈子 / 宠物、论坛作者态和文档作者态整理为一致的信息节奏。
- 固定作者态与治理态边界：普通 Owner / Editor 处理共享草稿，Owner 提交审核；Console 分别处理审核应用、发布、权限、审计和高风险治理。
- 在进入视觉代码前，先固定桌面密度、移动单列顺序、状态槽和停止线。

## 统一契约

### 多语言与内容边界

- `/workbench`、`/me`、资产、消息、通知、圈子、宠物、经验和 Docs 作者态的固定界面文案由 `radish.client` 对应业务域资源提供；共享组件通过 labels、formatter 或显式 locale 接收宿主文案。
- 系统类型、状态、筛选和动作资格只按稳定字段解析；`vo*Display`、当前语言下的服务端文案和错误消息不得参与控制流。已知词元显示本地文案，未知值使用业务域明确的 `Unknown` 策略；没有登记策略时保留稳定原值。
- 用户名称、帖子 / 消息内容、文档标题与正文、商品内容、等级名称、备注、冻结 / 撤销原因等配置型或人工内容没有稳定本地化标识时保持原文，不创建客户端猜测翻译表。
- 日期、相对时间、数字、分页、图表刻度和英文数量规则使用当前 locale；LongId 与后端 `long` 金额保持字符串安全，图表只在适配边界投影数值。
- 私域 API 失败统一保留 `ApiResponseError` 的 `httpStatus / code / messageKey / traceId`。页面按稳定字段决定重试、not-found、权限或冲突分支，复制诊断继续排除 token、支付口令、完整请求体和隐私正文。
- `/workbench` 与 `/me` 的摘要卡属于实际消费者，必须复用各业务域 presentation / formatter，不能重新引入硬编码文案或从 display 字段反推状态。

### 私域壳层

- 登录态头部保留品牌、私域导航、当前身份和同步 / 登录状态。
- “工作台”默认进入 `/workbench`，不直接打开 `/desktop`。
- 私域页面展示 `DisplayName / DisplayHandle`；`PublicId` 只用于 URL、分享和传参。
- `/desktop` 继续作为 WebOS 历史兼容入口，不承接新增正式 Web 主路径。

### 私域首页

- `/workbench` 的 dominant region 是正式 Web 功能地图和继续处理队列。
- 快速入口覆盖 `/me`、资产流水、订单 / 背包、通知、消息、圈子、宠物、我的内容、附件、历史和作者入口。
- 右侧身份操作组必须贴合真实按钮内容，不能用固定宽度外框撑出无意义空白；业务 rail 只在页面主体承接状态理解、决策或动作。
- 状态槽必须覆盖待处理、新通知、宠物状态、加载、空态、错误和权限限制。

代码对齐状态：

- `/workbench` 已补齐继续处理队列、私域状态 rail 和 mobile private 底栏承接；队列仅指向现有正式 Web 路由，不新增业务 API 或路由语义。
- E3-B 后 `/workbench` 不再只是功能地图：会汇总通知行动、聊天未读 / 提及 / 本地草稿、论坛发帖草稿、订单 / Docs / 宠物等继续处理项，并展示同步状态、草稿数、活动数和加载 / 错误提示。
- E5-A 后 `/workbench` 对通知或消息同步失败不再只显示普通错误；会生成“活动同步不完整”的可恢复队列项，引导用户直接进入通知或消息处理，并允许稍后刷新工作台重试。
- `/me` 首页已在个人状态与业务入口前加入隐私与安全边界提示；`/me/content`、`/me/history`、`/me/attachments` 和 `/me/experience` 已按 `P03-P06 / P23` 补任务状态、筛选上下文和移动单列节奏。F4-P 后正式代码在既有 `P03 / P23` 布局内扩展私有帖子收藏 tab、稳定分页、Unavailable 脱敏占位、按 Bookmark PublicId 移除和完整 `MeRoute` 来源返回；没有新增独立画板或页面族，不扩成收藏夹或跨对象收藏。

### 资产 / 订单 / 背包

- `/me/assets`、`/me/assets/transactions`、`/shop/orders`、`/shop/order/:id` 和 `/shop/inventory` 共享私域数据面节奏。
- 桌面端使用余额摘要、筛选工具条、资产流水表、订单详情 rail 和背包卡片。
- 订单详情展示支付、发放、取消状态、商品回看和回流来源；背包只展示已发放权益和可用状态。
- 公开商品 `intent=purchase` 登录后进入私域购买确认、订单详情和背包回流，不回跳 WebOS 商城窗口。
- 当前设计不新增独立售后 / 退款平台；不扩展转账、支付口令、完整钱包、资产风控或独立退款平台。

代码对齐状态：

- `P3-12-D9` 已将资产、订单和背包入口接入共享状态槽、私域数据卡片和移动单列任务流。
- 订单列表、订单详情和背包仍保留既有购买回流、订单详情、权益发放和来源返回契约；视觉实现不新增售后 / 退款 / 完整钱包能力。
- D62 后 `/me/assets`、`/me/assets/transactions`、`/shop/orders`、`/shop/order/:orderId` 和 `/shop/inventory` 已补任务流说明、对象上下文 rail 和移动单列承载；订单 / 商品 / 资产流水仍服务社区购买、权益回看和复访，不扩成完整售后或资产风控平台。
- E5-A 后资产、订单列表、订单详情和背包页面加载失败必须提供重试与复制诊断。诊断只包含模块、阶段、当前路径、错误摘要、目标 ID、筛选或分页状态，不包含支付口令、token、完整请求体或资产隐私正文。

### 消息 / 通知 / 治理结果 / 宠物 / 圈子

- `/messages`、`/notifications`、`/me/reports`、`/pet` 和 `/circle` 作为正式 Web 私域复访入口。
- 通知目标必须分流到正式 Web 路由，例如公开帖子、订单详情、文档详情和消息会话。
- `/me/reports` 只展示当前用户提交的举报收件编号、目标摘要、提交 / 结案时间和精简结果；不展示 Case 内部 ID、其他举报者、证据、内部备注、治理人员或具体处罚，也不提供撤回、催办、附件追加和管理员对话。
- 治理结案通知不直接携带案件目标；页面通过 `GetMyReports / GetMyReport` 回源，目标仍可访问时才使用既有结构化导航，失效时保留提交摘要和不可打开说明。
- 宠物只承接领取、命名、基础照顾、状态反馈和变化流水，不扩展经济系统或商城道具。
- 圈子展示关注动态、关系链和公开主页跳转，来源返回语义保持在正式 Web 内。

代码对齐状态：

- `P3-12-D10` 已将通知 / 消息入口接入私域任务摘要、入口级状态槽容器、Web 宽高约束和移动单列布局。
- `P3-12-D11` 已将圈子 / 宠物入口接入私域摘要、状态指标和移动单列任务流；关注关系、公开来源返回、宠物动作幂等和后端契约保持不变。
- 一对一私聊 A-D 完成后，`/messages` 已承接陌生请求、接受 / 拒绝、阻断 / 解除、归档 / 恢复、未读和消息深链；PC 与 mobile 复用同一服务端会话与成员 ACL。
- F4-B-C 后 `/notifications` 只消费服务端 `NotificationCategory`、权威分组 / 摘要和结构化 target；分类、计数、聚合与打开目标不得再扫描标题、正文、`businessType` 或 `ExtData` 猜测。
- F4-B-D 已验证偏好抑制、聚合竞态、分类 / 全部已读、删除、cursor、离线、多标签和目标失效；导航、Workbench 与 WebOS 继续只消费服务端 summary / revision，不在本地增减权威未读。
- 缺少或失效 target 的通知不伪造链接，保留可解释状态；聊天发送失败消息仍保留在本地，可重试、撤销或复制频道 / 消息 / 请求诊断。
- D62 后 `/messages`、`/circle` 和 `/pet` 已补会话 / 关系 / 照护任务提示和 mobile rail，继续服务社区复访、互动关系和状态反馈。

### 作者入口

- 不新增独立“作者工作台”路由；作者态由 `/forum/compose`、`/forum/post/:id?intent=answer|edit|history`、`/docs/mine`、`/docs/compose`、`/docs/edit/:id` 和 `/docs/revisions/:id` 承接。
- 论坛作者态与文档作者态在视觉节奏上保持一致，但页面形态必须贴合真实功能：论坛是发帖 / 编辑 / 问答，Docs 是文档树 / Markdown 编辑 / 版本回看。
- 论坛写入继续保留 `clientSubmissionId`；Docs 保存携带 `ExpectedDraftVersion`，提交和审核按草稿 / 正文双版本裁决。
- Docs 作者库按 Owner / Invitee / Editor 与服务端 `VoCan*` 展示动作；内置、已删除、Submitted 或失权文档明确显示只读原因。
- Docs 编辑页和修订页都应提供公开阅读真实 `href`，但编辑 / 修订导航本身留在作者态路由内；普通点击可以走内部导航，新开标签和复制链接仍依赖正式 Web URL。
- 作者态不包含审核决定、发布、权限策略、文档治理列表、回收站或 Console 管理动作；Apply 与 Publish 必须保持分离。

代码对齐状态：

- `P3-12-D12` 已将论坛发帖和 Docs 作者台接入作者任务摘要与共享状态槽。
- `P3-12-D13` 已移除通知 / 消息 / 圈子 / 宠物状态槽外层重复卡片，并统一论坛发帖和 Docs 作者摘要卡圆角；D9-D13 已完成 Gateway PC / mobile 成组验收。
- `P3-12-D41` 已将 Docs 作者库不可编辑文档的入口状态显式化：内置文档和已删除文档展示只读原因，权限、保存、上传、路由和版本回看契约保持不变。
- `P3-12-D42` 已补 Docs 编辑 / 修订页的公开阅读回跳，修订记录入口改为作者态内部导航，并用当前文档树快照避免目录异步加载覆盖编辑器草稿。
- F4-G 后 Docs 作者库、共享草稿、邀请响应、冲突恢复、审核状态和修订回看均已接入；作者态只处理创作、协作、保存和提交，不混入 Console 审核、发布、访问策略或高风险回收站动作。

### 编辑器 / 版本

- `R1-A01` 默认代表身份为“登录普通 Owner + Custom 已发布文档 + `Editing` 活跃共享草稿 + Accepted Editor”；`ChangesRequested`、`Submitted`、版本冲突和 Invitee / Editor 权限作为必要关键状态，不按角色与状态复制整页。
- 编辑器主区展示标题、正文、元信息、草稿版本、保存状态、提交 / 撤回和冲突恢复；Editor 不显示提交动作。
- 协作与审核侧栏展示 Owner、Invitee / Editor、审核状态、意见和事件；版本页只展示已批准 Revision。
- 编辑器加载目录树时只能影响父级选择、排序建议和目录展示，不应在用户已经进入 `/docs/compose` 或 `/docs/edit/:id` 后重建草稿并覆盖正在编辑的标题、正文、摘要或元信息。
- 版本回看以阅读、对比和留痕为主；版本回退、完整富文本、批量导入导出、撤回、归档和回收站治理若进入实现需单独拆分确认。
- Apply 后仍停留在作者 / 审核语境；只有独立 Publish 成功后公开详情才可见，未发布内容不得伪造公开链接成功态。

### 移动单列

- 移动端按单列顺序展示：状态栏、私域头部、用户状态、关键入口、复访消息、状态槽、边界提示和底部 tab。
- 移动端拆为工作台、我的状态、内容历史、资产流水、订单背包、通知、消息、圈子、宠物和创作 10 个任务页面，避免把桌面三栏压缩到手机宽度。
- 移动页必须围绕各自真实任务组织信息：工作台展示今日队列和功能地图，通知展示未读汇总和目标队列，消息展示会话上下文，宠物展示状态条和照护日志，创作展示草稿 / 发布检查 / 版本状态；不得只用统一 header + 简单卡片列表撑页。
- D51 之后的移动复核继续按 `P21-P30` 判断首屏摘要、真实任务内容、状态槽、tab / 筛选、底部空间和横向溢出；D54 已通过 Pencil MCP 读取设计源并收紧 `/me` 系列移动密度，且已补 Gateway PC / mobile 真实页面复核。
- 主要动作放在可触达区域，关键入口使用纵向列表，不依赖横向滚动或桌面三栏。
- 移动端继续复用当前 `WebShellHeader` 的共享底部导航和 Author 深链；不维护 Private / Author 专属五项底栏，不复刻 Dock、窗口系统、桌面背景或 WebOS app 外壳。

## 视觉约束

- 继续使用 `rx-*` 设计变量，与公开 Web 设计源保持同一 token 口径。
- 私域桌面默认使用中等偏紧密密度，资产 / 订单和作者态页面可比公开阅读页更紧凑。
- 卡片只用于功能入口、数据摘要、表格容器、状态块和必要工具面板，不把每个文本行都包成独立卡片。
- 不同功能页必须有领域特征：资产用余额 / 流水，订单用状态分组 / 详情时间线，消息用会话结构，创作用编辑器，宠物用状态与照护动作；禁止用同一三栏模板套所有页面。
- Docs 作者态 PC 页使用文档树、角色 / 草稿 / 审核状态、版本对比和协作侧栏形成信息密度；不得把 `/docs/mine`、`/docs/revisions/:id` 退化为泛用列表模板。
- 右侧 rail 必须服务状态理解、决策或动作，不能用大面积空白和装饰撑满页面。
- 移动端不做桌面布局缩小版，必须保持单列可读和稳定触控目标。
- 实现边界、技术停止线和 WebOS 退场说明只写入设计 / 记录文档，不作为普通用户可见面板进入真实 UI。
- 小字号说明和路由元信息优先使用 `rx-text-secondary`，`rx-text-muted` 只用于低优先级辅助标签，避免 11-12px 文本过淡。

## 实现顺序

1. 已以本说明、`.pen` 画板和 `F02` 共享壳层契约确认私域 / 作者态视觉实现边界。
2. `P3-12-D8` 已先落地共享壳层、状态槽和首批 private 页面结构对齐。
3. `P3-12-D9-D12` 已完成资产 / 订单 / 背包数据面、通知 / 消息复访、圈子 / 宠物、论坛作者态、Docs 作者态和移动单列任务流的首轮代码实现。
4. `P3-12-D13` 已完成 D9-D12 静态收口检查和 Gateway PC / mobile 成组验收。
5. D36+ 先确认 `P01-P30` 与真实路由族、移动单任务页和共享壳层的对齐缺口；D51 已完成首批移动密度收紧，D54 已完成 Private / Author Pencil 页面与 Gateway 真实页面对齐复核并收紧 `/me` 移动个人状态入口、摘要卡和内容 tab。后续回拉仍需保持业务契约不变，并执行对应 `radish.client` 类型检查 / 构建与必要页面 smoke。

## 当前不做

- 跨页面视觉改造按[代表页协作流程](pencil-representative-page-workflow.md)分级，R1 / R2 记录可编辑稿或代码原型，R3 记录继承依据和真实页面复核。
- 不把 WebOS Dock、窗口系统、桌面背景、窗口几何记忆或 `openApp` 语义迁入正式 Web。
- 不扩完整钱包、转账、支付口令、退款、资产风控、完整通知中心或完整聊天平台。
- 不把 Console 文档治理、权限策略、审核、回收站或高风险操作混入普通作者态。
- 不启动 Flutter 完整承接、移动版 WebOS、推荐算法或完整 PWA。
