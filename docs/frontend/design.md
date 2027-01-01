---
maintenance: living
---

# 前端设计文档

> Radish 第一开发阶段以前端 **WebOS / 超级应用** 为主入口完成首版交付，第二开发阶段完成公开 Web、Flutter Android MVP 与 Tauri 历史验证。`2026-08-15` 起正式只保留 Web / Flutter Native 两条产品线：Web 优先覆盖 PC / mobile 浏览器、公开分发、Author、Private 与 Console；Flutter 次级覆盖原生 PC / mobile 安装包，mobile-first、desktop stage-gated；`/desktop` 仅保留 WebOS 历史入口，Tauri 正式弃用。本文档描述当前前端事实、演进方向与相关实现约束。

## 1. 设计理念

### 1.1 第一阶段核心概念：WebOS

首版曾以浏览器内桌面为主入口。下图只描述 `/desktop` 的历史窗口行为，当前应用接入见[应用集成架构决策](app-integration.md)。

```
用户访问 radish.client
        ↓
桌面系统（Desktop Shell）
        ↓
根据显示规则呈现应用图标
        ↓
匿名可直接打开公开应用
        ↓
登录后解锁聊天 / 个人能力
        ↓
[论坛] [文档] [商城] → 窗口模式
[控制台] → 外部应用
```

### 1.2 当前定位：Web 优先、Flutter Native 次级

截至 `2026-08-15`，当前官方定位已经从“所有能力统一走桌面入口”和“三端并行分工”进一步收敛为：

- **纯 Web 壳层**
  - 面向公开浏览、分享传播、搜索流量、PC / 移动浏览器与登录后轻量链路
- **Flutter Native 次级原生产品线**
  - 保留 Android MVP 已有路径，长期覆盖 Android / iOS / Windows / macOS / Linux；mobile-first、desktop stage-gated，不提供 Flutter Web
- **WebOS `/desktop` 保留入口**
  - 面向已有桌面工作台能力和迁移过渡，不再作为新增功能默认承载层
- **Tauri 正式弃用资产**
  - 只保留历史代码与验证事实，不进入当前开发、UI、CI、构建、发布或验收门禁

当前决策以 [前端多壳层策略](/frontend/shell-strategy) 为准。

### 1.3 设计目标

1. **统一产品身份**：保持一个 Radish，而不是分裂成互不相认的多套前端
2. **权限控制**：公开内容匿名可访问，登录后能力按登录态与权限分层控制
3. **Web 优先体验**：浏览器默认入口服务公开访问、移动阅读、PC 浏览器使用和轻量登录后链路
4. **内容直达能力**：公开内容不强制要求先进入桌面再打开窗口
5. **受控扩展性**：Web 先覆盖 PC 与移动浏览器；Flutter 在明确原生价值成立时复用数据、认证和主题语义，移动与桌面按阶段门禁推进；Tauri 不进入扩展范围

### 1.4 当前边界

- 当前代码事实仍然保留 `Desktop Shell + WindowManager`，但该能力后续仅作为 `/desktop` 历史入口维护和迁移来源
- `Clients/radish.flutter` 已有登录、forum / docs / discover / profile、最近通知列表、商城与个人复访等路径。通知回流受目标字段限制，详见[通知列表与 Forum 回流](../guide/flutter-mobile-handoff.md#通知列表与-forum-回流)。
- [Flutter Native 专题](../features/flutter-native-product-ui-design.md)分别记录 Android AVD、iOS Simulator 与 macOS 本地运行证据。Windows / Linux 留至发布准备期，签名、更新和分发另验。Capacitor Android spike 只保留历史参考。
- Windows / macOS / Linux 的 Tauri 壳验证只作为历史事实保留；Tauri 正式弃用，长期桌面安装包由 Flutter Native 承接
- WebOS 桌面工作台当前已补首批“继续使用”复访面板：桌面首页按最近应用、最近浏览、我的轻回应分组承接已登录用户的回到工作台场景；最近应用使用本地轻量记录，最近浏览与我的轻回应复用既有 API 与工作台打开能力；forum 回流统一优先使用 `postPublicId`，旧 `postId` 仅作为兼容 fallback，docs / shop 仍保留现有 slug 或 long 路由兼容但不把旧 long 路径作为用户可见文案；该面板不等于完整历史中心，不扩删除 / 清空、跨端同步或新的后端 API
- 公开内容壳层当前已完成 `/discover`、forum、docs、个人公开页、公开榜单与公开商城浏览入口，并继续补到 forum 公开分类、forum 公开搜索与 docs 公开搜索首批：`/discover`、`/forum`、`/forum/category/:categoryId`、`/forum/search`、`/forum/post/:postId`、`/docs`、`/docs/search`、`/docs/:slug`、`/u/:identifier`、`/leaderboard`、`/leaderboard/:type`、`/shop`、`/shop/products` 与 `/shop/product/:productId` 都已可直接进入公开壳层；其中 forum detail 路由参数当前可承接 `Post.PublicId` 或旧 long 字符串，公开个人页路由参数当前可承接 `User.PublicId` 或旧 long 字符串，canonical / 分享 / 普通内容入口优先使用 `PublicId`
- 纯 Web 已开始承担根路径 `/` 与默认浏览器入口；普通浏览器 `/` 当前进入 `/discover` 公开分发页，公开内容壳层的已有路径是纯 Web 主线的第一批基础，不再回塞进 WebOS 窗口系统
- 纯 Web 登录态私域与作者态入口当前已覆盖 `/notifications`、`/circle`、`/me`、`/me/content`、`/me/history`、`/me/attachments`、`/me/experience`、`/me/assets`、`/me/assets/transactions`、`/shop/orders`、`/shop/order/:orderId`、`/shop/inventory`、`/messages`、`/pet`、`/forum/compose`、`/docs/mine`、`/docs/compose`、`/docs/edit/:id`、`/docs/revisions/:id`：分别承接权威通知收件箱 / 偏好 / 结构化目标、关注动态与关系链复访、个人状态与内容历史复访、资产流水、商城购买结果 / 订单 / 背包、一对一会话生命周期 / 消息定位、电子宠物领取与照顾、论坛发帖和 Docs 作者入口；这些路由不进入公开 sitemap，不替代 `/desktop` 的完整工作台能力，细节见 [纯 Web 私域复访入口设计说明](/frontend/private-web-revisit) 与 [私域与作者态 Web 工作流设计说明](/frontend/private-web-workflows-design)
- `/workbench` 当前作为正式 Web “更多”功能地图与社区活动中心，除公开浏览、登录态私域、后台治理和历史桌面四组功能地图外，还会汇总通知行动、聊天未读 / 提及 / 草稿、论坛草稿、订单 / Docs / 宠物等继续处理项；公共头部“更多”动作指向 `/workbench`，`/desktop` 作为 WebOS 历史工作台入口保留在功能地图内
- `/legal` 当前作为公开用户承诺入口，承载社区内容规范、隐私边界、账号安全、通知、虚拟商品和退款 / 不退款边界；`/legal` 与登录态 `/me` 复用同一套隐私与安全边界组件，帮助用户区分公开、本人私域、仅 Console 和不可公开数据。
- 正式 Web 当前已形成共享头部视觉和动作基线：PC 主导航固定为 `发现 / 论坛 / 聊天 / 更多`，右侧固定为 `通知 / 登录注册或头像用户名`；移动底栏固定为 `发现 / 论坛 / 聊天 / 更多 / 我的`。`/me`、`/circle`、`/pet` 归属“我的”，`/messages` 归属“聊天”，Docs、商城、榜单、规则、Console、订单 / 背包、作者态和 `/desktop` 兼容入口由“更多”进入 `/workbench` 承接；共享头部和移动底栏由 `components/web-shell/WebShellHeader` 承接，页面状态槽由 `WebStateSlot` 承接
- Web / Console 与 Flutter Native 各自维护组件、壳层和响应式代表设计。既有两个 v1 稿的范围见[历史设计源](/frontend/design-sources/)。
- `P3-12-D2 / D3 / D4 / D7` 历史批次曾分别扩展 `public-web-unified-experience.pen`、`private-web-workflows.pen` 与 `web-ui-foundation.pen`；这些文件及 `console-governance-workbench.pen` 现均只读留档，不再跨文件同步，功能口径继续见对应页面族说明
- `2026-07-30` 起采用[代表页设计协作](/frontend/pencil-representative-page-workflow)，只维护共享基座、R1 / R2 代表结构和关键状态，不按路由、主题、文案或功能点扩张完整页面镜像
- `P3-12-D8` 已将共享 Web shell 首批落入 `radish.client` 代码：`frontend/radish.client/src/components/web-shell/` 提供 `WebShellHeader`、`WebStateSlot` 和对应类型，公开 / 私域页面优先复用该目录，不再各自维护分叉 header、状态卡、移动 tab 或内容宽度硬编码
- 正式 Web 可恢复错误反馈遵循 [可恢复错误与诊断复制](/frontend/recoverable-error-diagnostics)：页面级加载失败、上传失败、聊天发送失败和通知目标缺失必须提供可继续行动的恢复路径与有限诊断上下文
- 进入跨页面视觉代码实现前，必须先确认对应设计说明、共享基座和代表页继承关系；R1 / R2 先确认所需的代表设计，R3 直接继承实现并截图复核，任何级别都不得把 public、private 或 Console 的 header、按钮、卡片样式写成分叉版本
- Console 当前已形成 `Case Desk` 设计方向：低饱和暖灰 / 纸色背景、轻侧栏、克制边框、明确按钮层级和可扫描的后台信息密度；旧设计稿在 `console-governance-workbench.pen` 留档，`R1-C01 / R1-C02` 保留为代表设计证据，但不直接复刻 Console 的管理后台信息结构
- Console 当前按页面类型选择实现基座：治理页使用“队列 / 详情 / 动作留痕”，表格 CRUD 使用“指标 / 工具条 / 表格 / 摘要栏”，设置页使用“分组导航 / 设置列 / 影响范围”，调度总览使用“关键指标 / 快捷操作 / 最近事项 / 右侧入口”；内容治理、经验治理、订单 / 商品、文档治理、用户管理和权限矩阵已补任务流提示和证据 rail，移动端内容治理优先按“筛选队列 -> 目标证据 -> 处理动作 -> 留痕回看”顺序承载；新增或明显改动页面优先复用 `--console-*` token、`AdminLayout` 和 `adminFeature.css`
- `/discover` 当前已从公开导航聚合页推进为公开内容流：首屏和内容区会复用公开帖子、公开文档、商品和榜单入口，让用户先在同一页面判断下一步阅读路径，再进入 forum / docs / leaderboard / shop / 公开主页
- `/discover` 当前继续保留公开来源返回；从公开专题页顶部回到“社区发现”时，应优先回到公开发现语境，而不是每次都丢回桌面或其他专题默认页
- 公开内容卡片当前要求输出真实公开 `href`：普通点击可以通过 `history.state` 保留来源返回，新标签打开、复制链接、canonical、OpenGraph、JSON-LD 和 sitemap 不携带来源状态或桌面窗口参数
- [公开论坛详情](../features/forum-public-app.md)支持登录后轻回应、固定两级回帖、帖子与回帖点赞及 reaction，发帖走 `/forum/compose`，回答、编辑与历史通过受控 intent 恢复。删除、投票提交、抽奖执行、通知中心和 Console 治理不进入普通读者详情。公开文档阅读与作者、治理入口分开。
- `/circle` 当前作为“我的圈子”登录后关系流入口，不进入公开 SEO 或分享范围；未登录访问走登录回流，登录后保留圈子来源，并允许继续把来源状态一次性交接给公开详情
- `/notifications`、`/me`、`/messages`、`/pet` 进入公开详情或公开个人页时同样使用一次性来源转交，返回文案分别保持“通知中心 / 我的状态 / 聊天 / 电子宠物”；新开标签、复制链接、canonical、OpenGraph 和 sitemap 仍只保留公开 URL
- forum 公开分类、公开标签、公开结构化类型与公开搜索承载分类 / 标签 / 类型上下文、关键词检索、帖子列表阅读、排序分页与详情回跳；[F4-Q](/features/forum-tag-public-discovery-seo-design)已完成标签相关主题、统一公开可见性、Gateway 首包 head、runtime canonical、不可用态 `noindex` 与 tags sitemap，并保持标签关注、推荐和独立标签首页后置
- 个人公开页首批当前只承载公开资料、公开统计、公开帖子与公开评论阅读；不把编辑资料、浏览记录、附件管理或完整关系链治理搬进公开壳层
- 个人公开页首屏当前也已开始补“公开主页阅读说明”这一类只读说明增强：优先解释基础资料、公开帖子 / 评论阅读与工作台边界，而不是把个人治理或账号历史动作误带进公开壳层；帖子与评论内容项必须给出明确的“打开帖子详情 / 打开评论上下文”动作，普通点击进入公开 forum 详情并保留当前公开主页来源返回
- 公开文档详情当前已补访问属性、文档属性和时间线三组元信息：访问属性展示可见性 / 发布状态，文档属性展示 slug / 来源类型，时间线展示更新时间 / 创建时间；公开 `/docs` 列表、目录、搜索和详情只展示公开已发布文档，登录可看、受限、草稿和已删除内容进入作者态或 Console 治理，不在公开阅读页混排
- 公开榜单首批当前承载榜单切换、分页、登录用户“我的排名”增强，以及用户榜单跳转个人公开页、热门商品榜单跳转公开商品详情；默认经验榜单页 `/leaderboard`（兼容 `/leaderboard/experience` 收口）会额外展示“经验体系公开展示”说明。榜单自身继续保持只读，不直接发起购买，也不把经验明细、订单、背包、资产或其他账号工作流搬进公开壳层
- 公开榜单的非经验榜单当前也已开始补轻量只读说明：用户榜单会强调“公开比较 + 公开个人页跳转 + 不带账号明细”，商品榜单会强调“只读展示 + 购买从商品详情登录后继续 + 订单 / 背包留在私域 Web 路由”
- 公开商城浏览首批当前承载首页、商品列表与商品详情阅读；购买确认通过 `/shop/product/:productId?intent=purchase` 进入登录后购买现场，订单和背包分别由 `/shop/orders`、`/shop/order/:orderId`、`/shop/inventory` 承接，举报或其他“我的”动作仍不搬进公开壳层
- 公开商城当前也已开始补结构化导览：`/shop` 与 `/shop/products` 会强调“先看内容 / 继续进入 / 不在这里”，商品详情则会明确“详情重点 / 登录后继续购买 / 订单与背包归属”，避免把公开浏览误读成完整私域商城页
- 公开文档搜索当前也已开始补结构化只读导览：`/docs/search` 会强调“先看结果 / 继续进入 / 不在这里”，把关键词检索、结果回跳与作者 / Console 治理边界拆清楚
- 公开入口的图片展示当前继续沿附件运行时 URL 口径：商品、榜单与社区分发页若引用仍有效的业务附件，不应再因后台清理误删而退化成前端 404 坏图
- `/discover` 内容流卡片在 PC 与移动视角下都要保持可扫描的信息密度、稳定高度和清晰去向；forum / docs / leaderboard / shop 分区推荐项在窄屏下也要保持一致的留白节奏
- Flutter forum 当前的登录、回流与轻互动语义也已进一步明确：详情页允许匿名用户从评论区或轻回应区原地发起 OIDC 登录，并在浏览器回跳后继续保留当前 `postPublicId / postId / commentId` 上下文；已登录壳层读取收件箱的最近分组，可手动标记单组已读。打开可用的论坛目标时尝试标为已读，并按需定位评论。[自动回归与设备复验](../features/notification-center-deepening.md#flutter-forum-target)分开记录。个人公开页、我的轻回应与最近访问回流均优先消费 `postPublicId / targetSlug / PublicId`，旧 `postId / routePath` 只保留为字符串 fallback；进入详情后再使用真实 `VoId` 执行评论、轻回应和定位类内部接口，不把公开标识误传给内部接口；纯文本发帖成功后打开新帖详情并使用详情返回的 `Post.PublicId` 展示公开链接，失败保留输入；评论发布 / 回复成功只更新评论区，轻回应发布成功只更新轻回应墙与局部反馈，不刷新正文或来源 tab；作者帖子正文编辑和作者根评论编辑已接入失败重试 `clientSubmissionId`，但富文本、附件、点赞、投票、子评论编辑、回答编辑、完整通知中心与系统通知栏推送仍不在当前边界内
- Flutter 公开主页当前会记录发现页、forum 作者入口和榜单来源；公开主页内继续打开帖子 / 评论详情后，Android Back 先回公开主页，再回原来源 tab，不把用户强制留在 profile tab
- Flutter 登录态“我的”页当前承接基础个人资料编辑：读取 `User/GetMyProfile`，保存 `User/UpdateMyProfile`，支持用户名、邮箱、展示名称、年龄和地址；保存成功刷新原生公开资料摘要。头像上传、密码修改、完整账号设置和关注管理仍不在当前 Flutter 边界内
- Flutter 原生文档详情当前复用 Web 公开文档路由口径：公开文档正文里的 `/docs/:slug`、完整公开 URL、`docs/:slug`、`./:slug` 与普通相对 slug 链接会继续打开原生文档详情；页内锚点、附件路径和非文档链接不在 Flutter 内扩成外部跳转或附件治理
- Flutter 原生 shop 当前承接公开商城列表、商品详情、登录态单商品购买、订单列表、订单详情、背包、订单扣款流水筛选和来源订单 / 商品查看；发现页来源回发现页，列表来源回商城列表。移动端购买固定为单商品动作，商品详情登录态先读取当前胡萝卜余额，再检查购买资格、输入支付口令并在成功后刷新余额和进入订单详情；订单详情可按订单 ID 查看扣款流水并进入背包发放确认，失败态保留商品、订单、背包或钱包来源上下文；购物车、退款、权益激活、道具使用和 Console 治理仍不在 Flutter 边界内
- Flutter 原生 forum / docs / shop detail 的公开链接展示与复制使用当前 Gateway Base URL 加 Web 公开路由，不复制内部 handoff、`radish://` deep link、API 地址、来源 tab 或评论定位状态；当前只提供剪贴板复制，不接系统分享 SDK、海报生成或分享统计
- 公开详情页来源返回使用 `history.state` 保留来源语义，不污染公开 URL、canonical、分享链接或 sitemap；详情加载后如需规范化到 `Post.PublicId`、`User.PublicId` 或真实 docs slug，replace 必须保留当前来源返回状态。公开商品详情需要继续购买时，当前通过 `/shop/product/:productId?intent=purchase` 进入正式 Web 登录回流，未登录用户可保存该返回路径并在 OIDC 回调后恢复到原商品详情。订单详情、订单列表和背包入口分别通过 `/shop/order/:orderId`、`/shop/orders`、`/shop/inventory` 承接，并要求登录后消费；`/desktop?app=shop...` 只作为 WebOS 历史工作台深链保留
- HTTPS Gateway 下的公开页面会把本地 HTTP 媒体、favicon、头像和 Markdown 附件归一到当前 Gateway origin；公开分享链接通过运行时公开域名配置生成，docs 分享保留锚点，canonical / sitemap 不携带临时来源状态；公开详情与公开集合页都会输出运行时 JSON-LD，但公开商品仍不把积分价格伪装成法币 offer
- 后续不立即删除现有 WebOS 路由，而是把 `/desktop` 作为保留入口；有长期价值的能力优先进入 Web，具有明确原生价值时再由 Flutter Native 次级承接

## 2. 系统架构

> 说明：下图只描述 `/desktop` 兼容路径，正式 Web 入口分派见 [entryRoute.ts](https://github.com/RadishIntelligence/Radish/blob/dev/frontend/radish.client/src/bootstrap/entryRoute.ts)。Web 优先、Flutter Native 次级、Tauri 正式弃用的职责分工，请优先参考 [前端多壳层策略](/frontend/shell-strategy)。

### 2.1 整体结构

```
┌────────────────────────────────────────────────────┐
│               Radish Desktop Shell                  │
│  ┌────────────────────────────────────────────┐    │
│  │ 状态栏：用户 | IP | 消息 | 系统状态         │    │
│  └────────────────────────────────────────────┘    │
│                                                     │
│  桌面应用图标（基于权限显示）：                       │
│  ┌─────┐  ┌─────┐  ┌─────┐  ┌─────┐              │
│  │论坛 │  │聊天 │  │商城 │  │文档 │              │
│  │ 📝  │  │ 💬  │  │ 🛒  │  │ 📄  │              │
│  └─────┘  └─────┘  └─────┘  └─────┘              │
│  ┌─────┐  ┌─────┐                                 │
│  │后台 │  │游戏 │  ... (更多应用)                  │
│  │ ⚙️  │  │ 🎮  │                                │
│  └─────┘  └─────┘                                 │
│  ↑ 仅管理员可见                                      │
│                                                     │
│  继续使用：最近应用 | 最近浏览 | 我的轻回应          │
│                                                     │
│  ┌────────────────────────────────────────────┐    │
│  │ Dock：论坛(运行中) | 聊天室(运行中)          │    │
│  └────────────────────────────────────────────┘    │
└────────────────────────────────────────────────────┘
```

### 2.2 技术架构

以 `frontend/radish.client/src/` 为基准，按用户入口定位代码。

| 任务 | 代码入口 |
| --- | --- |
| 浏览器入口、共享导航与状态槽 | `bootstrap/entryRoute.ts`、`components/web-shell/` |
| 公开内容与作者功能 | `public/`、`public/forum/`、`docs/` |
| 登录后访问与复访 | `workbench/`、`me/`、`messages/`、`notifications/`、`circle/`、`shop/`、`pet/`、`farm/` |
| 客户端状态与服务 | `stores/`、`auth/`、`services/`、`api/`、`config/env.ts` |
| 旧桌面与窗口应用 | `desktop/`、`apps/`、`widgets/` 和 `stores/windowStore.ts` |

Console、共享 UI 和 HTTP 客户端各有独立 workspace，见[前端技术栈](technical-stack.md)。第 3、4 节只用于排查旧桌面。

## 3. 应用注册系统

当前口径：

- WebOS 应用统一通过应用注册表声明图标、窗口类型、权限和入口组件
- 匿名可打开公开应用；登录后解锁聊天、个人中心等用户能力
- Console 仍作为外部后台入口，不嵌入 WebOS 窗口
- 最近应用、最近浏览、我的轻回应共同承接“继续使用”入口

应用注册、权限控制和继续使用入口细节见 [WebOS 应用注册与窗口系统](/frontend/webos-shell-architecture)。

## 4. 窗口系统

当前口径：

- 窗口状态集中管理，避免各应用自行维护窗口生命周期
- 普通窗口、工具窗口、外部应用入口按场景区分
- 最小化窗口不渲染内容，避免无意义资源占用

窗口类型、窗口管理器和状态管理细节见 [WebOS 应用注册与窗口系统](/frontend/webos-shell-architecture)。

## 5. 子应用开发

### 5.1 论坛应用示例

`/forum` 的公开浏览入口为 [PublicForumApp.tsx](https://github.com/RadishIntelligence/Radish/blob/dev/frontend/radish.client/src/public/forum/PublicForumApp.tsx)，列表、详情、搜索与发帖由公开页面族承接。旧桌面窗口由 [ForumApp.tsx](https://github.com/RadishIntelligence/Radish/blob/dev/frontend/radish.client/src/apps/forum/ForumApp.tsx) 承接。新增浏览器任务按[公开论坛专题](../features/forum-public-app.md)核对 URL、互动权限和来源返回。

### 5.2 后台管理应用

治理由独立的 `radish.console` 承担，Gateway 入口为 `/console/`。Client 仅按[跨应用导航契约](client-console-navigation-contract.md)传递受控 URL 与返回意图。旧桌面也通过外部链接打开 Console。

## 6. Web 与 Flutter Native 适配

### 6.1 当前现实

浏览器根路径进入 `/discover`。公开阅读、受控互动、私域与作者任务均通过真实路径承接。移动浏览器复用 Web 导航与状态语义，原生客户端使用独立 Dart UI。平台能力与验收范围见[多壳层策略](shell-strategy.md)。

### 6.2 规划策略

先确定 Web 路由、用户权限和返回语义。具有原生价值的任务再按[原生专题](../features/flutter-native-product-ui-design.md)判断覆盖范围。已实现的公开论坛互动与商城购买边界见第 1.4 节。

### 6.3 浏览器入口

入口分派依据路径和宿主。普通浏览器的 PC 与移动视口共享同一组页面路径。显式访问 `/desktop` 才进入旧窗口系统。

### 6.4 移动端布局

[WebShellHeader](https://github.com/RadishIntelligence/Radish/blob/dev/frontend/radish.client/src/components/web-shell/WebShellHeader.tsx) 承担 PC 头部与移动底栏。移动端使用 `发现 / 论坛 / 聊天 / 更多 / 我的`，通知由独立动作进入。页面加载、空态、错误和登录恢复参考 [WebStateSlot](https://github.com/RadishIntelligence/Radish/blob/dev/frontend/radish.client/src/components/web-shell/WebStateSlot.tsx)。

## 7. 技术栈

当前技术栈总览：

- React 19 + Vite（Rolldown）+ TypeScript
- npm workspaces 管理 `radish.http`、`radish.client`、`radish.console`、`radish.ui`
- API 客户端统一使用 `@radish/http`
- Web 是正式优先主线；Flutter Native 是次级原生安装包产品线，WebOS `/desktop` 保留历史入口，Tauri 正式弃用，Console 继续作为 Web 治理后台

专题细节见 [前端技术栈细节](/frontend/technical-stack)、[@radish/http](/frontend/http-client) 与 [前端 workspace 开发指南](/frontend/development)。

## 8. 设计系统

### 8.1 Design Tokens

Client 的产品主题变量见 [theme-tokens.css](https://github.com/RadishIntelligence/Radish/blob/dev/frontend/radish.client/src/theme/theme-tokens.css)。组件按品牌、操作、状态与背景选择语义 token，项目差异和兼容映射见 [UI 差异附录](ui-addendum.md)。

### 8.1.1 当前主题与 i18n 落地

当前口径：

- `radish.client` 主题状态由根级主题能力驱动；`default / guofeng` 为内置偏好，`theme-dark-night / theme-sakura` 为服务端 Theme 权益主题
- 新增 UI 改造优先复用语义 token，不继续扩硬编码颜色
- 正式 Web Header、PC / mobile 页面族、共享 UI 与 Ant Design 已统一消费当前有效主题；登录、停用、到期、撤销和登出时回退内置主题偏好
- client 翻译资源已按业务域拆分，client / Console 共用设备语言键但各自维护资源；Auth 使用 `.resx` 与文化 Cookie，HTTP 与共享 UI 分别通过 `@radish/http` 和 locale / labels 契约接线
- Console 后续新增或明显改动页面优先使用 `--console-*` 局部变量承接 `@radish/ui` / `--theme-*` token，并按页面类型复用 `adminFeature.css` 中的功能页、表格、设置、详情、工作台和摘要栏结构，不启动后台整站视觉重构
- 主题与 i18n 后续按业务域和页面族维护，不在设计入口追加命令级验证流水

主题与 i18n 落地细节见 [前端主题与 i18n 落地记录](/frontend/theme-i18n-implementation)、[视觉主题规范](/frontend/visual-theme-spec)、[视觉色彩参考](/frontend/visual-color-reference)、[UI 设计灵感参考](/frontend/ui-design-inspiration)、[Console 样式与 Token 使用说明](/frontend/console-style-guide) 与 [Console 表格布局说明](/frontend/console-table-layout-guide)。

### 8.1.2 Web UI 设计来源与评审

正式 Web 视觉推进按三层读取：

1. [视觉主题规范](/frontend/visual-theme-spec) 与 [视觉色彩参考](/frontend/visual-color-reference) 固定色彩、主题和 token 语义
2. [Web UI 共享基座设计说明](/frontend/web-ui-foundation-design) 固定跨 public / private 的 header、按钮、pill、卡片、状态槽和移动 tab 样板
3. [公开 Web 统一体验设计说明](/frontend/public-web-unified-experience-design)、[私域与作者态 Web 工作流设计说明](/frontend/private-web-workflows-design) 和 Console 相关设计说明固定业务端点信息架构

新任务按[代表页设计流程](/frontend/pencil-representative-page-workflow)确认评审范围、可编辑设计证据与桌面 / 移动验收。

### 8.2 基础组件

[共享组件出口](https://github.com/RadishIntelligence/Radish/blob/dev/frontend/radish.ui/src/components/index.ts)包括 `Button`、`Input`、`Select`、`Modal`、`BottomSheet` 与 `DataTable` 等。表格接入见 [Console 表格布局说明](console-table-layout-guide.md)。

### 8.3 图标系统

```typescript
// 使用 @radish/ui 封装的 Icon 组件（基于本地 Iconify JSON 集合）
import { Icon } from '@radish/ui/icon';

<Icon icon="mdi:forum" />
<Icon icon="mdi:chat" />
<Icon icon="mdi:cart" />
```

### 8.4 UI 组件资源库

组件资源库不再在设计入口中维护完整清单。当前入口只约束：

- 共享组件优先沉淀到 `@radish/ui`
- 业务壳层组件留在对应 workspace
- 视觉 token 与主题口径以 [视觉主题规范](/frontend/visual-theme-spec) 和 [视觉色彩参考](/frontend/visual-color-reference) 为准

组件库细节见 [@radish/ui 组件库](/frontend/ui-library)、[组件开发指南](/frontend/components) 与 [UI 组件资源库专题](/frontend/ui-component-resource-library)。

## 9. 性能优化

### 9.1 应用懒加载

旧桌面的 [AppRegistry.tsx](https://github.com/RadishIntelligence/Radish/blob/dev/frontend/radish.client/src/desktop/AppRegistry.tsx) 使用 `createLazyWindowApp` 和动态导入加载窗口应用。Console 走外部链接，无需在 Client 导入治理模块。

### 9.2 窗口渲染

[WindowManager.tsx](https://github.com/RadishIntelligence/Radish/blob/dev/frontend/radish.client/src/desktop/WindowManager.tsx) 遍历已打开窗口，跳过最小化项。窗口几何与业务参数见[旧桌面窗口系统](webos-shell-architecture.md)。

### 9.3 列表请求与状态

[公开论坛列表](https://github.com/RadishIntelligence/Radish/blob/dev/frontend/radish.client/src/public/forum/PublicForumList.tsx) 根据分类、页码和排序请求帖子。页面使用 React 状态保留列表、分页和神评摘要，按请求序号丢弃迟到响应。其他模块的缓存或刷新行为以各自实现为准。

## 10. 开发规范

### 10.1 WebOS 保留入口内的应用维护

排查旧桌面时按[应用注册与窗口系统](webos-shell-architecture.md)核对注册项、可见性、打开权限、窗口复用与位置恢复。新增浏览器能力按[应用集成架构决策](app-integration.md)选择入口。

### 10.2 应用间通信

同一 Client 内按模块复用已有状态与路由机制，如 [通知状态](https://github.com/RadishIntelligence/Radish/blob/dev/frontend/radish.client/src/stores/notificationStore.ts)与[聊天定位](https://github.com/RadishIntelligence/Radish/blob/dev/frontend/radish.client/src/messages/messagesRouteState.ts)。Client 与 Console 之间使用受控 URL，独立恢复会话。

### 10.3 路由规范

```
纯 Web 路由：/（普通浏览器当前进入 /discover）
WebOS 保留入口：/desktop
WebOS 内部应用状态：由 /desktop 内部 hash、query 或本地状态表达，不构成公开 URL 契约

示例：
/ - Web 默认入口（普通浏览器切向 /discover；Tauri 历史资产不再作为正式入口）
/desktop - WebOS 保留入口
/forum - 论坛首页
/forum/tag/community-news - 公开标签页（canonical slug）
/forum/question - 公开问答列表
/forum/poll - 公开投票列表
/forum/lottery - 公开抽奖列表
/forum/post/pst_... - 论坛帖子详情（旧 long 字符串兼容读取）
/docs - 文档目录
/docs/getting-started - 文档详情
/u/usr_... - 公开个人页（旧 long 字符串兼容读取）
/leaderboard - 公开榜单首页 / 默认经验榜单页（canonical；兼容 /leaderboard/experience 收口）
/leaderboard/hot-product - 公开榜单类型页
/forum/category/12 - 公开分类页
/shop - 公开商城首页
/shop/products - 公开商品列表
/shop/product/123 - 公开商品详情
/notifications - 登录态通知中心
/me - 登录态我的状态
/messages - 登录态聊天工作区
/pet - 登录态电子宠物
/farm - 从工作台进入的个人农场
/workbench - 功能地图与继续处理入口
/console/ - 独立治理后台
```

### 10.4 应用集成架构决策

当前集成结论：

- 正式 Web 的功能地图使用 `/workbench`，WebOS 内置应用只保留在 `/desktop`
- Console 保持独立后台，不嵌入 WebOS
- 外部工具通过受控跳转进入，不在桌面壳内强行 iframe 化

完整决策依据、选择标准和最佳实践见 [前端应用集成架构决策](/frontend/app-integration)。

### 10.5 公开内容 SEO 与分享基线

当前公开内容基线：

- 公开路由输出运行时 head 与 canonical
- forum / docs / shop 详情和公开个人页提供 canonical 复制入口
- forum / docs / shop 详情和公开个人页输出运行时 JSON-LD
- API + Gateway 已承载动态 sitemap index 与 `static / forum / docs / shop` 分片
- Gateway 已对公开集合页和 forum / docs / shop 公开详情做首包 head snapshot 注入；正文 HTML、完整 SSR / SSG 和预渲染继续后置

完整 URL 范围、head 契约和后置边界见 [公开内容 SEO 与分享基线](/frontend/public-seo-sharing)。

## 11. 迭代与交付（导航）

- 里程碑、按周计划与当前进度：由[当前进行中](../planning/current.md)确定，[开发路线图](/development-plan)说明整体方向
- 具体周更与变更记录：以 [开发日志](/changelog/) 为准
- 本文档仅描述前端架构与设计约束；若迭代中出现影响架构的关键决策，请同步 [前端多壳层策略](/frontend/shell-strategy)、[当前进行中](/planning/current) 并在开发日志中记录。

## 12. 构建拆包策略

当前策略：

- 应用入口继续按动态导入懒加载
- 第三方库和高频应用按 `manualChunks` 拆分
- chunk size warning 只按真实加载性能和复用收益治理，不为消除提示做无边界拆分

拆包细节、当前结果和后续边界见 [前端构建拆包策略](/frontend/build-chunking)。

## 13. 参考资料

- Nebula OS 原型：`public/webos.html`
- 窗口拖拽：react-rnd
- macOS Big Sur 设计规范
- Windows 11 设计规范
- [UI 设计灵感参考](/frontend/ui-design-inspiration)

---

> 本文档是 Radish 前端架构事实来源之一；当前路线口径请以 [前端多壳层策略](/frontend/shell-strategy)、[当前进行中](/planning/current) 与 [开发路线图](/development-plan) 为准。WebOS 交互范式仅适用于 `/desktop` 保留入口。
