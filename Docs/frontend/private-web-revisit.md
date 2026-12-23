---
maintenance: living
---

# 纯 Web 私域复访入口设计说明

> 状态：执行中
>
> 最后更新：2026-12-23（Asia/Shanghai）
>
> 本文说明纯 Web 登录态私域复访入口的当前设计边界。阶段进度、验证流水和日结记录不写入本文。

## 定位

纯 Web 私域复访入口用于让登录用户在普通浏览器中直达高价值私域场景，不需要先进入 WebOS `/desktop` 工作台。

当前已落地八组入口：

| 路由 | 主要任务 | 数据边界 | 不承担 |
| --- | --- | --- | --- |
| `/workbench` | 正式 Web 功能地图、继续处理队列、公开 / 私域 / 作者态入口承接 | 现有正式 Web 路由、静态任务入口、私域状态 rail | 推荐系统、全局待办 API、WebOS Dock、窗口系统 |
| `/notifications` | 按分类 / 未读筛选聚合通知，批量已读或删除分组，调整通知偏好并进入结构化目标 | 权威收件箱、服务端 summary、偏好、结构化 target、`revision` 对账 | Web Push、浏览器 / 移动系统通知栏推送 |
| `/circle` | 查看关注动态、我的关注、我的粉丝，并从关系链进入公开帖子或公开个人页 | `UserFollow` 汇总、关注动态、关注 / 粉丝列表、`Post.PublicId`、`User.PublicId` | 推荐算法、短动态、转发 / 引用、私信、联邦协议 |
| `/me` | 查看我的状态、公开主页入口、资产入口，并通过 `/me/content?tab=bookmarks` 复访私有帖子收藏 | 公开资料、经验摘要、经验明细、胡萝卜余额、近期流水、我的内容、帖子收藏、浏览历史、附件、经验详情 | 完整资料编辑、转账、支付密码、安全设置、资产风控、论坛作者态、收藏夹与跨对象收藏 |
| `/shop/orders`、`/shop/order/:orderId`、`/shop/inventory` | 查看商城订单、订单详情和背包；从公开商品详情购买成功后确认订单结果 | 当前用户订单、订单状态、商品快照、背包权益 / 消耗品、订单通知回流 | 公开分享、购物车、退款、权益激活、道具使用、Console 治理 |
| `/messages` | 复访聊天频道与一对一会话、处理陌生人消息请求、定位与搜索消息、使用 Reaction / 置顶 / 轻量阅读回执、从成员进入公开主页后返回聊天 | 频道列表、会话分区、私聊请求与归档、消息历史、搜索 cursor、`channelId/messageId` 定位、Chat Hub、精确已读游标与发送者受限回执 | 公开聊天室成员管理、完整私有群组管理、公告覆盖分析、移动系统通知 |
| `/pet` | 领取和照顾当前用户电子宠物、查看状态与最近流水 | 宠物主档、四类照顾动作、每日次数 / 冷却、最近状态流水 | 萝卜币消耗、商城物品、社区任务奖励、Console 数值配置、公开主页名片渲染 |
| `/farm` | 从 Workbench 进入，领种、播种、等待、收获与再次播种 | 每人一块地、玩法库存、服务端成熟时刻和幂等操作流水 | 牧场、好友协作、商城兑换、Console 调参 |

这些入口是登录态页面，不进入公开 sitemap，不输出 public head / canonical / JSON-LD，也不替代 WebOS `/desktop` 的完整工作台能力。

## 共享壳层与状态槽

私域复访入口统一接入 `radish.client` 共享 Web shell：

- `WebShellHeader` 负责正式 Web PC header 与移动底栏；Public / Private 页面共用产品级主导航，PC 固定为 `发现 / 论坛 / 聊天 / 更多`，右侧为 `通知 / 登录注册或头像用户名`，移动底栏固定为 `发现 / 论坛 / 聊天 / 更多 / 我的`。
- `/me`、`/circle`、`/pet` 和 `/me/*` 归属“我的”。`/messages` 归属“聊天”，`/notifications` 归属右侧通知动作。农场、订单 / 背包、Docs 作者态、论坛作者态、Console、规则、榜单、公开文档、公开商城和 `/desktop` 兼容入口归属“更多”。
- `WebStateSlot` 负责加载、空态、错误、权限限制、登录恢复和普通信息状态，不再让 `/me`、`/messages`、`/notifications`、`/circle`、`/pet` 等页面分别维护不同视觉的状态卡。
- 私域页面进入公开帖子、公开个人页或商品详情时，仍按来源转交规则保留“返回我的状态 / 消息 / 通知中心 / 我的圈子 / 电子宠物”等语义；共享壳层不改变公开 URL、canonical、分享链接或 sitemap。
- 移动端内容区需要保留 `--rx-mobile-shell-offset` 对应的底部空间，避免 floating tab 遮挡状态槽、列表末尾或关键动作。
- E8 后 `/workbench` 作为“更多”功能地图承接公开商城、榜单、Docs、规则和兼容入口；移动底栏不再按 public / private 分叉，不把低频入口挤入一级底栏。

通知未读角标由共享 `notificationStore` 承接，但数据真值始终来自 `GetInboxSummary`。正式 Web header、Workbench 与 WebOS Dock 不自行增减未读数；`NotificationInboxChanged` 只携带变更提示和单调 `revision`，重复、乱序、重连、重新获得页面可见性或 cursor 过期时统一刷新权威 summary，必要时重载列表。跨标签页只广播“需要对账”的信号，不复制某个标签页的本地计数。

如果后续某个私域页确实需要新的 header 或状态变体，先回到 [Web UI 共享基座设计说明](/frontend/web-ui-foundation-design) 确认适用范围，再进入代码。

## 路由与登录恢复

| 入口 | 允许的 URL | 登录恢复 |
| --- | --- | --- |
| `/workbench` | 只允许无 query / hash 的 `/workbench` | 当前作为功能地图可公开访问；进入私域子任务时由目标路由自行处理登录恢复 |
| `/notifications` | 只允许无 query / hash 的 `/notifications` | 匿名访问时保存 `/notifications`，登录后回到通知列表 |
| `/circle` | `/circle` 或 `/circle?tab=feed|following|followers&page={n}` | 匿名访问时保留合法 tab / page，登录后恢复到原圈子分页 |
| `/me` | `/me`、`/me/assets`、`/me/assets/transactions`；`/me/content` 支持受控 tab / page，包括 `tab=bookmarks`；另含 `/me/history`、`/me/attachments`、`/me/experience` 的合法 query | 匿名访问时保存合法 `/me` 子路径，登录后回到对应私域页面；从收藏进入公开详情后使用完整 `MeRoute` 精确返回原 tab / page |
| `/shop/*` 私域 | `/shop/orders`、`/shop/order/:orderId`、`/shop/inventory`；公开商品购买意图使用 `/shop/product/:productId?intent=purchase` | 匿名访问时保存合法商城私域路径或购买意图，登录后回到订单 / 背包 / 商品购买上下文 |
| `/messages` | `/messages` 或 `/messages?channelId={id}&messageId={id}` | 匿名访问时保留合法频道 / 消息参数，登录后恢复定位 |
| `/pet` | 只允许无 query / hash 的 `/pet` | 匿名访问时保存 `/pet`，登录后回到电子宠物页面 |
| `/farm` | 回流仅接受无 query / hash 的 `/farm`，可收口尾斜线 | 匿名进入后由登录按钮回流，登录完成后按当前用户加载地块与库存。[农场契约](../features/farm-first-loop.md) |

`channelId` 和 `messageId` 必须保持字符串口径，并通过聊天参数解析器校验。外部来源不得把 Snowflake ID 转成 JavaScript `number` 后再拼 URL。
`/circle` 的 `tab/page` 必须通过 `circleRouteState` 规范化，非法参数回到 `feed` 与第一页；规范化替换不得清掉当前标签页已保存的公开来源返回状态。

## 通知目标分流

纯 Web `/notifications` 只使用服务端返回的 `NotificationTargetVo.voKind` 分流，不读取标题、正文、关键字、`extData` 或 `businessType` 猜测目标：

| `voKind` | 目标 |
| --- | --- |
| `ForumPost` | 优先使用 `voPostPublicId` 进入 `/forum/post/:id`，可携带合法 `voCommentId` 定位，并记录来源为通知 |
| `ChatConversation` | 使用 `voChannelId` 进入 `/messages`，可携带合法 `voMessageId` 定位 |
| `UserProfile` | 优先使用 `voUserPublicId` 进入 `/u/:identifier`，并记录来源为通知 |
| `ShopOrder` | 使用 `voOrderId` 进入 `/shop/order/:orderId` |
| `Inventory` | 进入 `/shop/inventory` |
| `Experience` | 进入 `/me/experience` |
| `DocsDocument` | 使用 `voDocumentSlug` 进入公开文档详情 |
| `GovernanceCase` | 使用 `voGovernanceCaseId` 进入 Console 治理入口，并保留返回通知中心参数 |
| `None` | 不提供跳转动作；目标已失效时根据服务端 `voUnavailableReason` 展示本地化原因 |

规则原则：

- 优先使用纯 Web 可承接的公开详情、公开个人页和消息复访入口。
- 订单、背包和资产流水已进入正式 Web 私域路由；转账、支付口令、安全设置等高风险资产能力继续保留在后续专题或 WebOS 历史入口。
- 通知目标来源状态只保存在当前标签页的一次性来源转交中，不进入公开 URL、canonical、分享链接或 sitemap。
- 目标字段缺失、非法或服务端判定资源不可用时保持通知可读，但不回退到首页、论坛或相似业务页面；是否仍可访问由目标页继续执行自身 ACL。

## 来源返回

私域入口进入公开页面时，需要保留“从哪里来”的返回语义。

| 来源 | 公开目标 | 返回文案 |
| --- | --- | --- |
| `/notifications` | `/forum/post/:id`、`/u/:identifier` | 返回通知中心 |
| `/circle` | `/forum/post/:id`、`/u/:identifier` | 返回我的圈子 |
| `/me` | `/u/:identifier`、最近复访中的公开详情 | 返回我的状态 |
| `/messages` | `/u/:identifier` | 返回聊天 |
| `/pet` | `/u/:identifier` 公开个人页中的可空宠物名片 | 返回电子宠物 |

普通点击使用来源转交；新开标签、复制链接和分享链接只保留公开 URL。

## 与 WebOS 的关系

WebOS `/desktop` 继续保留聊天、通知中心、个人中心、萝卜坑、商城和工作台级编辑能力。纯 Web 私域入口只迁移浏览器里最常用的复访能力：

- 通知：分类 / 未读筛选、聚合触发者、权威 summary、分组 / 分类 / 全部已读、删除分组、偏好、结构化目标与 `revision` 对账；正式 Web 与 WebOS 复用同一收件箱状态。
- 工作台：正式 Web 功能地图、继续处理队列和私域 / 作者态入口分流，不迁移 WebOS Dock 或窗口几何。
- 圈子：关注动态、我的关注、我的粉丝和进入公开帖子 / 公开个人页的来源返回。
- 我的：个人状态、公开主页、资产入口、我的内容、私有帖子收藏、完整浏览历史、附件管理和经验详情；收藏只由 `UserPostBookmark` 与 `/me/content?tab=bookmarks` 承接，关注关系权威入口仍是 `/circle`。
- 商城：公开商品详情登录后继续购买、订单列表、订单详情和背包；WebOS 商城窗口继续保留历史深链。
- 消息：频道列表、`互相关注 / 陌生人私信 / 好友群组 / 公共频道` 服务端权威分区、通知定位、搜索、Reaction、置顶、轻量阅读回执、请求处理、归档、成员 ACL、消息幂等和附件访问；一对一私聊与阅读回执分别以对应权威专题为准，前端不根据频道名称、在线状态或本地计数推断关系和阅读事实。
- 宠物：领取、命名、状态展示、四类照顾动作、每日次数 / 冷却展示和最近流水；公开 `/u/:id` 只消费同一次公开资料响应中的字段白名单 `VoPet`，不复用私域宠物状态。

后续若要扩展公开聊天室成员管理、完整私有群组管理、公告覆盖分析、转账、支付口令、安全设置、资料编辑深水区、Web Push / 系统通知栏或宠物经济系统，必须重新评审产品边界和验证范围。

## 实现入口

前端入口：

- `Frontend/radish.client/src/components/web-shell/WebShellHeader.tsx`
- `Frontend/radish.client/src/components/web-shell/WebStateSlot.tsx`
- `Frontend/radish.client/src/workbench/WorkbenchApp.tsx`
- `Frontend/radish.client/src/notifications/NotificationsApp.tsx`
- `Frontend/radish.client/src/circle/CircleApp.tsx`
- `Frontend/radish.client/src/circle/circleRouteState.ts`
- `Frontend/radish.client/src/me/MeApp.tsx`
- `Frontend/radish.client/src/me/MeAssetsPage.tsx`
- `Frontend/radish.client/src/me/meRouteState.ts`
- `Frontend/radish.client/src/shop/ShopEntry.tsx`
- `Frontend/radish.client/src/shop/shopRouteState.ts`
- `Frontend/radish.client/src/public/shopRouteState.ts`
- `Frontend/radish.client/src/messages/MessagesApp.tsx`
- `Frontend/radish.client/src/pet/PetEntry.tsx`
- `Frontend/radish.client/src/pet/PetApp.tsx`
- `Frontend/radish.client/src/pet/petRouteState.ts`
- `Frontend/radish.client/src/bootstrap/entryRoute.ts`
- `Frontend/radish.client/src/services/authReturnPath.ts`
- `Frontend/radish.client/src/services/notificationInboxSync.ts`
- `Frontend/radish.client/src/utils/notificationNavigation.ts`

复用能力：

- 通知页面、Workbench、正式 Web header 与 WebOS Dock 复用 `Frontend/radish.client/src/apps/notification/NotificationCenter.tsx`、`notificationStore` 和 `notificationInboxSync`，不各自维护未读真值。
- 圈子入口复用 `UserFollow` 关注关系接口，帖子入口优先使用 `Post.PublicId`，用户入口优先使用 `User.PublicId`。返回时按[当前分区总数](../features/circle.md#circle-page-recovery)修正越界页码，保留原分区。有效页没有可见用户时保留翻页入口。
- 消息入口复用 `Frontend/radish.client/src/apps/chat/ChatApp.tsx` 和 `ChatHub`。
- 公开来源返回复用 `publicRouteNavigation` 的一次性来源转交。
- 我的状态入口复用 `meRouteState`、`authReturnPath` 和正式 Web `/me/*` 子路径，不复用 WebOS `ProfileApp` 顶层窗口壳。
- 宠物接口统一通过 `Frontend/radish.client/src/api/pet.ts` 调用 `@radish/http`，展示派生集中在 `Frontend/radish.client/src/pet/petPresentation.ts`。

## 验证口径

改动这些入口时，按风险分层覆盖：

- 路由与登录恢复：`authReturnPath.test.ts`、`entryRoute.test.ts`。
- 我的状态与个人中心：`meRouteState.test.ts`、`authReturnPath.test.ts`、`entryRoute.test.ts`、`realUsagePathContracts.test.ts`。
- 商城私域与购买回流：`shopRouteState.test.ts`、`authReturnPath.test.ts`、`entryRoute.test.ts`、`notificationNavigation.test.ts`、`realUsagePathContracts.test.ts`。
- 圈子入口使用 `circleRouteState.test.ts`、`authReturnPath.test.ts` 和 `publicRouteNavigation.test.ts` 验证路由。分页恢复、异步刷新与空态分别见 `circleData.test.ts`、`circlePresentation.test.ts`。关系写入与来源返回按[双账号清单](../guide/public-navigation-regression.md#profile-denial-check)复验。
- 电子宠物入口与展示派生：`authReturnPath.test.ts`、`entryRoute.test.ts`、`petPresentation.test.ts`。
- 通知权威状态与分流：`notificationInbox.test.ts`、`notificationNavigation.test.ts`。
- 正式 Web 私聊与 Hub 生命周期：`chatDirectConversationStatic.test.ts`、`messagesRouteState.test.ts`。
- 正式 Web 消息搜索：`chatMessageSearch.test.ts`，并复核搜索结果不写入普通历史消息 Store。
- 消息回应、置顶与阅读回执：`chatMessageReaction.test.ts`、`chatMessagePin.test.ts`、`chatReadReceipt.test.ts`、`chatStore.test.ts`，覆盖 revision、账号 reset、失效重读与最后消息投影边界。
- 来源返回：`publicRouteNavigation.test.ts`、`realUsagePathContracts.test.ts`。
- 前端类型与构建：`npm run type-check --workspace=radish.client`、`npm run build --workspace=radish.client`。
- 真实页面 smoke：Gateway 下覆盖 PC `1920x1080` 与移动 `390x844 @ DPR 3`；涉及点击时结合直接导航和来源状态校验，不把 Chrome 插件事件派发不稳定直接判定为页面缺陷。
