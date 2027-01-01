---
maintenance: living
---

# 前端多壳层策略

> 状态：执行中
>
> 最后更新：2026-12-22（Asia/Shanghai，平台运行证据仍按原日期）
>
> 本页只保留壳层分工、归属判断和当前边界。公开入口落地流水、RC 记录和批次细节不写入本页。

## 结论

Radish 的当前前端投入顺位为 **Web 优先、Flutter 次级**。

2026-10-12 已确认[官方客户端与自部署实例连接规划](client-server-connection-plan.md)。Flutter Native 同一官方安装包必须支持运行时选择官方端点或自部署后端，无需重新编译。Web 继续使用实例同源入口和同一构建产物的运行配置。[macOS 游客选择服务器](client-server-connection-plan.md#selection)已支持匿名校验、保存和启动复验，[登录与会话](client-server-connection-plan.md#auth-binding)绑定经复验的当前服务器，[本地最近访问和主题权益](client-server-connection-plan.md#local-privacy)按实例和账户隔离。[运行时切换](client-server-connection-plan.md#runtime-switch)仅在游客菜单或启动恢复页开放，须确认后重建会话、请求、仓库和导航。同一份 Release 已通过[本机双实例主流程联验](../records/f4-flutter-native-macos-dual-instance-runtime-2026-12-12.md)，官方端点另验。

Web 承担浏览器默认入口、公开访问、登录后使用、SEO、分享以及 PC / 移动浏览器体验，是功能、视觉和验收的正式优先主线。Flutter Native 是次级原生安装包产品线，目标覆盖 Android、iOS、Windows、macOS 与 Linux；移动优先，桌面达到阶段门禁后再产品化，不机械追平 Web。Tauri 正式弃用并只保留历史资产。WebOS 不再作为未来功能扩展方向，只保留在 `/desktop` 作为历史桌面工作台入口。

当前前端策略固定为 **Web 优先 + Flutter Native 次级 + WebOS 历史兼容 + Tauri 弃用隔离**：

| 壳层 | 主要用户 | 主要设备 | 主要任务 | 交互形态 |
| --- | --- | --- | --- | --- |
| 纯 Web 壳层 | 游客、轻登录用户、PC / 移动浏览器用户 | 手机 / 平板 / 桌面浏览器 | 浏览帖子、查看详情、访问公开主页、阅读文档、轻互动、逐步承接登录后高价值功能 | 单任务、直达内容、响应式 Web |
| Flutter Native 次级产品 | 原生安装包用户 | Android / iOS / Windows / macOS / Linux；Android AVD、iOS Simulator 与 P8-B2 macOS 本地运行已验收 | Web 边界成立后承接高价值阅读、参与与复访；mobile-first、desktop stage-gated | 移动触控与生命周期；桌面键鼠、焦点和窗口自适应 |
| WebOS 保留入口 | 历史桌面工作台用户 | 桌面浏览器 | 继续访问既有桌面工作台能力，承接迁移过渡期 | Dock、窗口系统、工作台 |
| Tauri 弃用资产 | 无正式目标用户 | 历史 Windows / macOS / Linux 验证 | 仅保留既有代码与验证资产，不再立项 | 历史 Tauri 系统壳 + Web UI |

这不是立即删除 WebOS，也不是要求把 WebOS 全部功能一次性迁移到纯 Web。WebOS 从“桌面主线”收缩为“保留入口和迁移来源”；后续新功能默认不进入 WebOS，已有能力按真实使用价值选择迁移、保留、后置或重做。

## 当前多端方向

1. **纯 Web 壳层**
   - 面向匿名访问、轻登录使用、外链分享、搜索流量、PC 浏览器与移动浏览器
   - 已完成 forum / docs / `u/:identifier` / leaderboard / shop / discover 首批公开入口收口；`/discover` 当前是公开内容流，公开 docs 详情已补只读元信息分组，公开个人页内容项已补明确打开动作，`/u/:identifier` 当前优先使用 `User.PublicId`，`/circle` 作为登录态关系链复访入口接入公开详情来源返回
   - 已完成 `/notifications`、`/circle`、`/me`、`/shop/*` 私域、`/messages`、`/pet` 等登录态私域入口，分别承接权威通知收件箱 / 偏好 / 结构化目标、关系链复访、完整个人中心子路径、商城购买 / 订单 / 背包、一对一会话生命周期 / 消息定位、电子宠物领取与照顾
   - 已完成 `/forum/compose` 和 `/forum/post/:postId?intent=answer|edit|history` 首批论坛作者态 Web 路径，发帖、问答回答 / 采纳、作者帖子编辑和帖子编辑历史查看不再必须进入 WebOS 论坛工作台
   - 已完成 `/workbench` 正式 Web 功能地图，用于让普通浏览器用户发现公开浏览、登录态私域、后台治理和 `/desktop` 历史桌面入口
   - 已按 `F02` 共享壳层契约落地 `radish.client` 代码：`components/web-shell/WebShellHeader` 承接 public / private PC header 与移动底栏，`WebStateSlot` 承接加载、空态、错误、权限和登录恢复状态；public / private 移动任务流已按真实内容优先、状态槽和底部留白规则完成首批收口
   - 后续作为 Web 浏览器默认入口继续补齐响应式体验、轻交互和登录后高价值链路
2. **WebOS 保留入口**
   - 仅面向已有 `/desktop` 桌面工作台能力和迁移过渡，排障见 [WebOS 兼容说明](webos-quick-start.md)
   - 不再作为新增功能默认承载层
   - 既有聊天、通知、个人中心、创作、继续使用等能力按价值逐步迁移到纯 Web 或 Flutter
3. **Flutter Native 原生安装包**
   - Flutter Android MVP 已完成第一轮 RC 验收。Android 与 macOS 共用选择面板、实例认证和账户分区。[Android 运行时切换](client-server-connection-plan.md#android-runtime-switch)已通过离线测试，游客可确认启用已验证的站点。[双 AVD 验收](client-server-connection-plan.md#android-dual-instance)中专用包完成两站切换，原包仍受本机证书信任阻塞
   - 当前已补齐榜单、轻量 forum 通知列表、公开主页来源返回、forum 评论发布 / 回复、纯文本发帖、公开商城列表与详情、登录态单商品购买、订单 / 背包 / 钱包回流、公开详情链接复制和 docs 原生阅读内链等高价值移动主路径
   - 作为次级产品线继续承接高价值原生路径，但新能力先在 Web 固定产品边界，不默认追平 Web；iOS 在共享 UI 稳定后单独完成平台验收
   - 系统推送、后台任务、商店分发、原生生命周期或原生交互等能力仍需证明明确价值后单独进入批次
   - 桌面端已在 macOS 验收单窗口、系统浏览器 OIDC、Keychain / preferences 及键鼠输入。同一份本机 Release 已验证两个自部署实例之间的切换。后续本机候选又复验了[论坛详情返回保护](../features/flutter-native-product-ui-design.md#forum-detail-leave)与[会话恢复](../features/flutter-native-product-ui-design.md#macos-session-recovery)。Windows / Linux 当前为 unsupported 内存壳，发布准备期按 P8-C / D / E 验收。签名、更新与分发独立处理
   - Flutter Web 不进入路线；Console、SEO 与完整 Author 默认继续由 Web 承担
4. **Tauri 历史资产**
   - Tauri 正式弃用，不进入日常开发、UI、CI、构建、签名、分发或验收流程；原 `Clients/radish-tauri/` 壳层已归档至仓外 `../HistoricalAssets/Radish/radish-tauri/`
   - 既有窗口、loopback 登录、deep link、安装器等结果只作为历史验证事实保留，不构成恢复入口
   - Flutter Native 承接长期桌面安装包目标；不得因桌面原生需求恢复 Tauri 或重新绑定 WebOS

## 功能归属

### 优先进入纯 Web 壳层

- 论坛列表、帖子详情、公开评论阅读
- 轻回应墙与轻量互动展示
- 公开个人主页
- 文档阅读与搜索
- 公开榜单、公开商城浏览、社区发现分发
- 登录后轻量个人链路、通知复访、会话 / 消息定位、个人状态 / 成长 / 资产流水、个人内容 / 浏览历史 / 附件 / 经验详情、购买 / 订单 / 背包等适合浏览器直达的功能
- 论坛作者态中的发帖、问答回答、作者编辑和编辑历史查看

### WebOS 仅保留和迁移

- 聊天室
- 通知中心完整管理
- 个人中心历史窗口能力
- 桌面首页“继续使用”复访入口，例如最近应用、最近浏览、我的轻回应
- 复杂创作器、更重的编辑体验和工作台级批量操作
- 多窗口切换与工作台级使用场景

上述能力不代表继续在 WebOS 扩展。它们只是现有保留项，后续若仍有长期价值，应优先迁移到纯 Web；只有明确依赖原生能力时才条件承接到 Flutter。

### Flutter Native 已有资产与新增条件

以下条目描述已经落地的 Android MVP 资产；后续新增仍需证明原生价值，并服从 Web 优先顺位：

- 移动原生导航、Android Back 来源返回、系统浏览器 OIDC 回跳和本地会话恢复
- forum / docs / shop 等公开详情的原生阅读、公开链接展示与复制
- forum detail 中适合移动原生上下文的评论发布 / 回复、轻回应发布和登录回流
- 登录后可查看收件箱最近分组，手动或打开通知时标记单组已读。只有可用的 `ForumPost` 目标才可打开帖子与评论。[共享层回归](../features/notification-center-deepening.md#flutter-forum-target)已通过，[Android 双站专用包](client-server-connection-plan.md#android-notification-return)已验证真实评论回流，默认入口仍待受信环境复验。
- 发现页、榜单、公开主页、商城列表与详情之间的移动来源返回
- 登录态“我的”页中的基础个人资料编辑、最近访问、订单 / 背包、胡萝卜资产和经验记录等移动私域复访入口
- 后续移动底部栏按 `发现 / 论坛 / 聊天 / 更多 / 我的` 收敛：`聊天` 只承接会话、私聊和频道，`通知` 不进入底部主导航而作为右上角动作或通知中心入口，`更多` 承接文档、商城、榜单、规则和兼容入口，`我的` 聚焦个人资料、收藏、订单、背包、钱包和设置

Flutter 不复刻 WebOS 工作台，也不因次级产品线定位自动扩完整通知中心、完整商城工作台、完整账号设置或桌面治理能力。compact、medium、expanded 可以采用不同导航和编排；跨端一致性优先体现在任务归属、入口命名、登录恢复、返回语义、状态语义和错误状态上。具体 UI 与阶段门禁见 [Flutter Native 产品化与 UI 重构](/features/flutter-native-product-ui-design)。

### 按价值再判断是否双端承载

- 商城购买与登录后链路
- 排行榜 / 经验展示
- 萝卜坑的部分公开 / 轻量能力
- 更深的社区分发页

原则不是“所有能力都双端同步”，而是“所有新能力先在 Web 中成立；具有明确原生价值时再进入 Flutter”。WebOS 不再作为新功能候选，Tauri 正式弃用。

## 路由与迁移策略

产品端与 Console 的跨应用真实 URL、`returnTo / backTo` 分工、OIDC 往返保持、UI 过渡和原生外部承接统一遵循 [Client 与 Console 跨应用导航契约](/frontend/client-console-navigation-contract)。

`radish.client` 的浏览器入口由 `BrowserAppRouter` 统一解析并在最外层挂载 `BootstrapGate`。公开页、Workbench、登录态私域、WebOS Root 和 `/oidc/callback` 都先完成首次管理员状态检查，再挂载实际页面；业务入口组件不再各自重复包裹门禁。该边界保证初始化未完成时不会提前进入 OIDC 或局部应用，同时避免不同入口出现不同的首次部署体验。

- 当前保持增量迁移，不立即删除 WebOS 路由结构
- 普通浏览器根路径 `/` 已切向 Web 公开分发页 `/discover`；Tauri 历史资产仍保留 `/desktop` 兼容入口但不继续开发；历史 `?demo` 认证测试页已移除，`/oidc/callback` 保留为独立正式回调入口
- `/workbench` 固定作为正式 Web “更多”功能地图，并作为产品级主导航中的一个普通页面；`/desktop` 只作为功能地图中的 WebOS 历史入口和旧深链承接点
- 公开内容直达路由已经覆盖 `/discover`、`/forum`、`/forum/post/:id`、`/docs`、`/docs/:slug`、`/u/:identifier`、`/leaderboard`、`/shop` 等首批路径；forum detail 优先使用 `Post.PublicId`，公开个人页优先使用 `User.PublicId`，旧 LongId 字符串只保留兼容读取
- 公开内容主路由坚持使用服务端可见的真实路径，不采用 `/shell#page` 或 `/desktop#...` 这类 hash shell 作为公开资源地址
- 公开壳层中的可导航动作必须提供真实 `href`：普通点击可以由 React 拦截并写入 `history.state` 保留来源返回，新开标签、复制链接、辅助点击、canonical、OpenGraph、JSON-LD 和 sitemap 只能依赖公开真实路径
- 公开页头部、发现流、论坛列表 / 搜索 / 标签 / 类型流、文档目录 / 搜索 / 详情、榜单、商城和公开个人页都遵循同一链接契约；不再用无 `href` 的按钮承担页面跳转语义
- 论坛详情中的轻回应、评论、问答回答、作者编辑和历史入口也必须保留对应 `intent` 真实链接；普通点击可恢复当前页工作区，新开标签或复制链接仍能表达同一登录回流意图
- 公开详情页的来源返回状态保存在 `history.state`，用于刷新或浏览器历史恢复后保留返回语义；该状态不进入 canonical、分享链接或 sitemap
- 公开详情加载后如果要规范化旧标识或非标准路径，例如 forum 旧 long、公开个人页旧 LongId 或 docs slug 归一，应用内 `replace` 必须保留当前标签页的来源返回状态，不能让 canonical 替换清掉“返回社区发现 / 我的圈子 / 我的状态 / 聊天”等语义
- 登录态个人圈子固定使用 `/circle`，用于承接当前用户关注动态、关注列表和粉丝列表；它不是公开 SEO 路由，不进入 sitemap，也不复刻论坛详情、评论、点赞或推荐算法
- 从 `/circle` 普通点击进入公开帖子详情或公开个人页时，使用当前标签页一次性来源转交补足返回“我的圈子”；新开标签、复制链接、canonical、分享链接和 sitemap 仍只使用公开 URL
- 登录态私域复访固定使用 `/notifications`、`/circle`、`/me`、`/shop/orders`、`/shop/order/:orderId`、`/shop/inventory`、`/messages`、`/pet` 承接权威通知收件箱、关系链复访、个人状态与个人中心子路径、商城订单 / 背包、一对一会话和电子宠物照顾；这些路由都不进入公开 sitemap，也不替代 `/desktop` 的窗口工作台能力
- 公开商品详情继续购买使用 `/shop/product/:productId?intent=purchase` 表达登录后购买意图；canonical、分享链接和 sitemap 仍使用 `/shop/product/:productId`
- 论坛作者态正式 Web 路径固定使用 `/forum/compose` 与 `/forum/post/:postId?intent=answer|edit|history`；这些 intent 只用于登录回流和作者态现场恢复，不进入公开 canonical、OpenGraph、JSON-LD 或 sitemap
- 从 `/me`、`/messages` 或 `/pet` 普通点击进入公开个人页时，使用当前标签页一次性来源转交补足返回“我的状态”、“聊天”或“电子宠物”；分享链接和公开 canonical 仍只使用 `/u/usr_...`
- 私域复访入口的路由、登录恢复、通知目标分流和验证口径见 [纯 Web 私域复访入口设计说明](/frontend/private-web-revisit)
- 公共页与登录态页面共享同一套产品级主导航；不再把公开页、私域页和工作台页拆成三套全局入口。“更多”进入 `/workbench`，`/desktop` 保留为历史工作台入口但不作为新增功能主动作
- 农场 `/farm` 从 `/workbench` 的私域分区进入，使用正式 Web 的登录回流与独立农场库存，访问规则见[首批农场契约](../features/farm-first-loop.md)。
- Flutter 原生详情复制公开链接时沿用同一组 Web 公开路由：forum 使用 `/forum/post/:publicId`，docs 使用 `/docs/:slug`，shop 使用 `/shop/product/:productId`；应用内来源、评论定位和 tab 状态不进入复制链接
- `/desktop` 仅作为 WebOS 保留入口，但允许作为历史工作台深链承接点
- WebOS 可在 `/desktop` 内部使用 hash、query 或本地状态表达窗口恢复和局内导航，但这些状态不构成公开 URL 契约
- 当前允许的 `/desktop` 外部承接参数包括：
  - `?app=shop&productId=...`：打开 WebOS 商城商品详情；正式 Web 购买回流优先使用 `/shop/product/:productId?intent=purchase`
  - `?app=shop&orderId=...`：打开商城订单详情，要求已登录后消费
  - `?app=shop&view=orders`：打开商城订单列表，要求已登录后消费
  - `?app=shop&view=inventory`：打开商城背包，要求已登录后消费
  - `?app=chat&channelId=...&messageId=...`：保留现有聊天深链，要求已登录后消费；纯 Web 通知里的聊天目标默认转入 `/messages?channelId=...&messageId=...`
- Tauri 历史客户端不再恢复；Flutter desktop 也不把 `/desktop` 或 WebOS 作为默认 UI

## 纯 Web 共享壳层规则

`radish.client` 的纯 Web public / private 页面不再各自维护一套 header、移动底栏和状态卡。当前代码入口固定为：

```text
frontend/radish.client/src/components/web-shell/
├── WebShellHeader.tsx
├── WebShellHeader.module.css
├── WebStateSlot.tsx
├── WebStateSlot.module.css
└── index.ts
```

使用规则：

- Public / Private 页面默认共用一套产品级主导航：PC 导航固定为 `发现 / 论坛 / 聊天 / 更多`，右侧固定为 `通知 / 登录注册或头像用户名`；移动底栏固定为 `发现 / 论坛 / 聊天 / 更多 / 我的`。
- `/me`、`/circle`、`/pet` 和 `/me/*` 归属“我的”；`/messages` 归属“聊天”；`/notifications` 归属右侧“通知”；Docs 作者态、论坛作者态、订单 / 背包、Console、规则页、榜单、公开文档、公开商城和 `/desktop` 兼容入口归属“更多”。
- 右侧登录态账号动作展示真实 `userName`，不展示公开句柄、`displayHandle` 或 `name#index` 组合名；公开句柄只在个人主页、榜单、作者信息等需要区分公开身份的内容区展示。
- 页面可以传入 `navItems / actionItems / mobileNavItems` 覆盖具体动作，但这只能用于同一产品级导航内的定向收敛；不能绕过共享组件另写平行壳层，也不能把“更多”做成突出于主导航之外的大 CTA。
- 聊天详情页在移动端允许隐藏底部栏，优先保证消息列表、输入框和键盘空间；聊天列表页仍使用统一底部栏。聊天左侧会话列表按 `互相关注 / 陌生人私信 / 好友群组 / 公共频道` 分区呈现；当前 `ChannelVo` 已预留 `voConversationKind` 用于后端补齐关系和群组分类，在缺少该字段时 `Public` / `Announcement` 归入公共频道，`Private` 归入陌生人私信，不用名称或描述猜测关系。
- `WebStateSlot` 统一承接 `loading / empty / error / notFound / permission / auth / info` 状态；状态动作如果会导航，必须优先给出真实 `href`，普通点击再按页面语义拦截。
- 移动单列页面需要给内容区保留 `--rx-mobile-shell-offset` 底部空间，避免浮动底栏遮挡最后一屏内容。
- 移动首屏优先展示真实任务内容；公开说明卡、经验说明、作者边界提示和轻量引导只能作为辅助区，不应压住列表、正文、商品、榜单、公开内容或私域任务队列。
- 公开内容宽度使用 `--rx-content-max-width`、`--rx-content-reading-width`、`--rx-content-narrow-width` 这些语义 token，不在页面 CSS 中持续新增硬编码宽度。

这些规则只覆盖正式 Web public / private 壳层；WebOS `/desktop` 的 Dock、窗口系统和窗口几何记忆继续留在 WebOS 维护线，Console 仍按 Console 专用 shell 与后台信息密度实现。

## WebOS 能力迁移判断

迁移判断不按“应用数量”推进，而按用户路径价值推进：

| 类别 | 判断 | 当前例子 |
| --- | --- | --- |
| 已有纯 Web 主路径 | 进入维护补漏，不重复迁移 | `/discover`、`/forum` 公开列表 / 详情、`/docs` 阅读、`/leaderboard`、`/shop` 公开浏览、`/u/usr_...` |
| 已完成首批纯 Web 私域迁移 | 登录后复访、权威通知收件箱、个人状态、完整个人中心子路径、商城交易、一对一会话 / 消息定位、电子宠物照顾和正式 Web 功能发现 | `/notifications`、`/circle`、`/me`、`/shop/orders`、`/shop/order/:orderId`、`/shop/inventory`、`/messages`、`/pet`、`/workbench` |
| 已完成首批纯 Web 作者态迁移 | 浏览器直达的论坛创作与作者反馈，不复刻 WebOS 三栏工作台 | `/forum/compose`、`/forum/post/:postId?intent=answer|edit|history` |
| 应优先评估纯 Web | 后续仍有真实浏览器直达价值、但不适合直接复刻 WebOS 的轻量能力 | 轻任务复访、受控的资产 / 经验联动展示、宠物公开名片与经济联动 |
| Flutter Native 次级承接 | Web 产品边界已成立，且路径具有明确原生价值 | 高频移动复访；桌面宽屏阅读、键鼠效率与安装体验 |
| 保留在 `/desktop` | 需要多窗口、工作台、开发者工具或当前低频桌面语义 | 组件库预览、Scalar 入口、复杂工作台级编辑 |
| 后置或重做 | 只是历史 WebOS 形态遗留，或需要新产品边界先明确 | 完整聊天平台重构、完整创作器、完整钱包安全设置 |

首批迁移决策已完成 `/notifications`、`/circle`、`/me`、`/shop/*` 私域、`/messages`、`/pet` 和论坛作者态正式 Web 路径；后续不把聊天、通知、钱包安全设置、商城高风险能力、完整创作器和宠物经济系统同时搬迁，也不把完整聊天平台、完整资产风控、宠物公开名片或 Console 数值配置作为同一批前置门槛。

## 当前明确不做

- 不做“移动版 WebOS”
- 不要求所有页面同时进入移动和桌面首批；按页面族与平台门禁推进
- 不把 WebOS 全部功能一次性迁移到纯 Web
- 不把公开内容强行塞回窗口系统
- 不把新功能默认加入 WebOS
- 不机械扩展 Flutter、追平 Web 全部功能或在共享 UI 未稳定时启动平台分发工程
- 不把 Capacitor 作为移动端产品化路线
- 不恢复 Tauri，不再处理其签名、自动更新、SmartScreen、生产 Auth 或公开分发链路
- 不把 WebOS 作为 Flutter desktop 的默认体验
- 不引入 Flutter Web 或独立 Flutter Console

## 判断规则

讨论某个功能放哪里时，优先回答四个问题：

1. 它是“看内容”还是“做事情”？
2. 它主要发生在公开访问，还是登录后的长期使用？
3. 它在手机上是否应该一跳直达？
4. 它是否真的需要多窗口和工作台语义？

- 如果偏公开、偏直达，优先进入纯 Web 壳层
- 如果是登录后轻量链路，优先进入纯 Web，不因已有 Flutter 代码重复实现
- 如果是 WebOS 既有多任务能力，只做维护或迁移评估
- 如果能力依赖移动安装包、系统推送、后台任务或原生生命周期，且 Web 产品边界和移动价值已经明确，再由 Flutter 次级产品线承接
- 如果能力在桌面安装包中能通过宽屏编排、键鼠输入、窗口生命周期或本地集成形成独立价值，并通过共享 UI 门禁，再由 Flutter desktop 分平台承接
- Tauri 保持正式弃用，不作为任何功能归属候选
