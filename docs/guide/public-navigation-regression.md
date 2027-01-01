---
maintenance: living
---

# 公开入口与回跳回归清单

[验证基线](validation-baseline.md)按改动选择场景。这里保留各入口的人工检查点，按[浏览器 Smoke](browser-smoke.md)分别核对 PC、移动布局、匿名和登录状态。检查点本身不代表已验收。

## forum 主线

- 公开阅读：`/forum/post/:postId` 直链在移动公开壳层下打开时，帖子 ID 保持原始字符串；该参数可为 `Post.PublicId` 或旧 long 字符串，新增分享 / 回流入口默认优先生成 `PublicId` 路径
- 通知跳转按[通知中心](notification-center.md)核对。Web 和 Flutter 按可用的 `ForumPost` 目标进入帖子与评论，不从正文猜目标。Flutter 另核对来源返回和切站隔离，[Android 专用包已验证真实评论](../records/f4-flutter-android-notification-return-2026-12-22.md)，默认入口仍待受信环境复验。
- 浏览回跳：个人主页浏览记录、桌面最近浏览和 Flutter 最近访问命中 forum / docs 时，`routePath / targetId` 回跳不再经过 `Number(...)` 降精度，且优先使用 `postPublicId / targetSlug / PublicId` 回到详情
- 我的轻回应回看：WebOS 与 Flutter 从“我的轻回应”回到帖子详情时，优先使用 `VoPostPublicId`，旧 `VoPostId` 只作为字符串 fallback；详情加载成功后再使用真实内部 `VoId` 访问评论、轻回应和定位接口
- 深链 / 窗口参数：`openOrReuseApp('forum', appParams)` 与 forum 窗口首屏解析对 `postPublicId / postId / commentId` 继续保持字符串口径，先用 `postPublicId` 或旧 `postId` 确定帖子，再用 `commentId` 做评论定位
- 可见文案：公开分享、通知、最近阅读、我的轻回应、个人公开页回跳和 forum 详情普通文案不应展示长帖子 ID、评论 ID、作者 ID 或分类 ID；旧 long 只承担兼容打开或内部定位
- 列表补查：公开列表、桌面列表与搜索结果若批量补查 forum 神评预览，返回对象的 `postId` 键不得再经 `Number(...)` 转回前端映射，否则大整数帖子会出现“帖子可读但神评摘要丢失”的隐性回归
- 通知附加对象：forum 相关通知若在 `extData` 里附带额外业务对象 ID（如 `lotteryId`），这些字段也必须由服务端显式序列化为字符串，不能只保证主 `postId` 正确而让附加 ID 继续落成 JSON number

## 个人公开页

- 公开个人页：`/u/:id` 直链在公开壳层下打开时，`id` 可以是 `usr_...` PublicId 或旧 LongId 字符串，均不得被前端数值化；旧 LongId 加载成功后应 replace 到 `/u/usr_...`，PublicId 路由刷新仍应正常读取同一用户
- 分页规范化：`/u/:id` 的 `tab / page` 会稳定回写到 URL；若直接打开越界页码，当前会 replace 收口到最后一页，而不是停留在空页 URL
- forum 作者跳转：公开 forum 列表、帖子详情与评论作者入口跳到 `/u/:id` 时，优先使用 `User.PublicId`；缺少公开标识时仍不因大整数用户 ID 被前端当作 `number` 而打开失败
- 公开个人页回跳：从公开个人页点击帖子 / 评论对应入口跳回 `/forum/post/:postId` 时，`postId` 继续保持字符串口径
- 登录态识别：直接打开 `/u/:id` 时，公开壳层也会完成认证初始化；登录用户查看自己主页时，不会因为 `userStore` 未预热而误显示关注按钮
- 公开个人页分享：`/u/:id` 顶部复制入口应优先复制 `/u/usr_...` canonical 链接，不包含 `/desktop`、窗口参数或临时来源状态；嵌入浏览器 / 权限受限上下文应走同步 textarea fallback，避免误报复制失败

<a id="profile-denial-check"></a>

### 双账号复验互动拒绝

沿用[圈子联验](../features/circle.md#circle-live-relationships)的本机隔离环境和两个独立登录会话，记录两人原有的关注与私聊会话。桌面与移动 Web 交换角色，每个入口单独验证。

1. A 打开 B 的公开主页，确认可以关注、发消息。B 在自己的会话屏蔽 A。保持 A 的页面打开，在关系通知到达前点“关注”。解除屏蔽、重读并确认可互动后，重新屏蔽，改点“发消息”。若通知已使按钮禁用，本次只能证明通知刷新，需另取样本验证拒绝路径。
2. 以 `UserFollow/Follow` 或 `DirectConversation/GetOrCreate` 返回 `UserBlock.InteractionUnavailable` 为起点，核对页面立即禁用互动，撤下旧计数和屏蔽入口，主动读取 `GetFollowStatus`。记录拒绝、重读和通知的先后。只看 HTTP 409 无法区分业务原因。
3. 暂停 `GetFollowStatus` 的真实响应，观察读取期间的按钮和计数，再原样放行。读回后仅按服务端权限显示操作。A 看不到屏蔽方向或私聊重试提示。核对拒绝前后的关注和会话记录，确认拒绝没有新增写入。通知到达后触发的读取单独计数。
4. 另测两种交错。第一组暂扣 A 关注成功的响应，B 屏蔽 A 后让 A 发起私聊。第二组暂扣 A 私聊成功的响应，B 屏蔽 A 后让 A 点关注。每组都等页面收到拒绝并完成重读后，再放行旧响应，确认按钮、计数和地址保持正确。私聊成功时可能已创建会话，按拒绝前的实际记录对照。解除屏蔽后不自动恢复原关注。
5. 单列[模拟异常回归](../features/user-block-relationship-isolation-design.md#profile-interaction-denied)。重读失败时重试只读关系，不重发写入。普通网络错误及其他冲突仍允许重试原操作。

### 从圈子进入与返回

从 `/circle` 的动态、关注和粉丝分区分别进入帖子或主页，返回后保留原分区和有效页码。列表缩页时按该列表的 `voTotal` 修正地址，必要时重新读取有效末页。总数大于零但本页无可见用户时保留页码和翻页入口。切换分区后，迟到的摘要、列表或错误不得覆盖当前视图。[分页恢复与异步刷新](../features/circle.md#circle-page-recovery)

## 公开榜单

- 公开榜单：`/leaderboard` 与 `/leaderboard/:type` 直链在公开壳层下打开时，会直接进入榜单阅读页，而不是回到桌面 `Shell`
- 类型切换：切换不同榜单类型后，URL 会稳定回写到对应规范路径；默认经验榜单收口到 `/leaderboard`，其他榜单继续落到 `/leaderboard/:type`，刷新后仍能恢复当前榜单
- 经验展示：默认经验榜单页 `/leaderboard` 当前会额外补一块只读的“经验体系公开展示”说明区；兼容直链 `/leaderboard/experience` 会自动收口回 `/leaderboard`，且不会把“我的经验明细 / 经验交易记录”搬进公开壳层
- 用户跳转：用户类榜单点击排行项时，优先使用 `voUserPublicId` 跳到 `/u/usr_...`；缺少公开标识时才用旧 `voUserId` 字符串兼容，不因大整数用户 ID 被前端当作 `number` 而打开失败
- 榜单回跳：从 `/discover` 或公开榜单进入 `/u/usr_...` 后，返回动作会优先回到原榜单与公开来源链路，而不是异常跳桌面或退回其他专题默认页
- 登录增强：直接打开 `/leaderboard` 时，公开壳层也会完成认证初始化；登录用户在用户类榜单下可见“我的排名”，未登录或商品类榜单不会误显示该信息
- 商品只读边界：热门商品榜单本身只做公开排行阅读；商品行可以进入公开商品详情，但不得直接发起购买或跳到订单、背包、资产和其他账号工作流，购买仍只由商品详情的登录回流入口承接

## 公开商城浏览

- 公开商城首页：`/shop` 直链在公开壳层下打开时，会直接进入公开商城首页，而不是回到桌面 `Shell`
- 列表状态：`/shop/products` 的 `category / q / page` 会稳定回写到 URL，刷新后仍能恢复商品列表上下文
- 详情直链：`/shop/product/:productId` 直链在公开壳层下打开时，会直接进入只读商品详情，而不是要求先登录或回落桌面窗口
- 来源返回：从 `/discover` 或 `/shop/products` 进入 `/shop/product/:productId` 后，详情页返回动作会优先回到原公开来源，而不是一律退回默认商品列表
- 来源返回持久化：公开详情来源返回状态保存在 `history.state`，刷新或浏览器历史恢复后仍应保留来源返回语义，但复制链接、canonical、Open Graph 和 sitemap 不应带入该状态
- 外部 ID：公开商品详情路由与前端读取链路不会把外部 `productId` 强制扩大成前端 `number`，刷新和回跳时保持原始字符串口径
- 可见文案：公开商品详情 head title / description、最近浏览卡片和回流提示不应直接回显旧 long `productId`；`/shop/product/:productId` 仍作为当前兼容 canonical 与打开路径保留
- 公开详情购买意图：公开商品详情 canonical 仍为 `/shop/product/:productId`；登录后继续购买使用 `/shop/product/:productId?intent=purchase`，该 intent 不进入 canonical、Open Graph 或 sitemap
- 登录后购买回流：未登录用户从公开商品详情触发购买时，应保存 `/shop/product/:productId?intent=purchase` 一次性返回路径；OIDC 回调成功后恢复到原商品详情，随后购买按钮继续走登录态购买流程
- 订单 / 背包正式 Web：`/shop/orders`、`/shop/order/:orderId`、`/shop/inventory` 要求登录后消费，匿名态不应误显空订单或空背包；购买成功和订单通知应优先进入正式 Web 订单详情
- WebOS 深链兼容：`/desktop?app=shop&productId=...`、`orderId=...`、`view=orders`、`view=inventory` 仍作为历史工作台深链保留，但不作为普通浏览器默认购买回流验收目标

## 公开社区分发页

- 公开分发页：`/discover` 直链在公开壳层下打开时，会直接进入公开社区分发页，而不是回到桌面 `Shell`
- 按[公开发现](../features/discover-public-app.md#discover-feed-pagination)核对 `PublicDiscover/GetFeed` 混合流。帖子、问答、评论和文档进入对应公开详情，贡献者进入公开主页，频道摘要进入需登录的消息页。榜单与商城保留独立入口。
- 从发现页普通点击进入帖子或文档详情后，核对来源返回。切换语言期间放行上一轮续页的成功与失败响应，当前内容、社区脉搏、游标和加载状态应保持不变。续页失败保留已读内容，以原游标重试并按 `voKey` 去重。
- [待解决优先](../features/discover-public-app.md#discover-pending-questions)进入 `/forum/question?sort=pending`，置顶和普通问题各自优先展示未采纳答案的提问，仍可读已解决问题。翻至第二页，进入详情并刷新，再返回原排序和页码。另核对最新问答和热门讨论各自保留原排序。
- 统一入口：forum / docs / leaderboard / shop / `u/:id` 顶部的“社区发现”轻入口会稳定回到 `/discover`，不会异常跳桌面或丢失公开壳层样式
- 真实链接：公开内容卡片和用户内容入口保留真实公开 `href`；普通点击可保留来源返回，新标签打开和复制链接不应丢到桌面或带入来源状态
- 只读边界：公开分发页当前只承载公开内容分发与只读跳转，不扩展登录后工作台动作、桌面治理入口或其他重交互能力

## forum 公开详情轻参与

- 详情直链：`/forum/post/:publicId` 或旧 long 兼容路径在公开壳层下打开时，会直接进入公开帖子详情，不回退到桌面 `Shell`
- 匿名阅读：未登录状态可以阅读正文、轻回应墙和评论树
- 登录回流：匿名用户触发轻回应、根评论、回答、作者编辑、历史查看、赞赏或收藏时，保存带受控 `intent` 的一次性帖子返回路径。评论、轻回应或评论赞赏回流可同时带 `commentId`，OIDC 回调后核对帖子、定位和动作
- 发帖入口：`/forum/compose` 未登录访问应保存正式 Web 返回路径，登录后回到发帖现场；发帖成功后进入正式 Web 帖子详情
- 登录参与：已登录用户可在公开详情直接发布轻回应和两级回帖，并执行帖子 / 回帖点赞与 reaction；成功后按服务端回包和实时事件更新局部状态
- 分享边界：分别用无定位和带有效 `commentId` 的帖子验证 Web 运行时的复制链接、canonical、`og:url` 和 JSON-LD。仅后者保留评论定位，两者均排除 `intent`、来源状态和桌面窗口参数。单独检查 Gateway 首包与 sitemap 的帖子地址
- 公开详情支持内容举报，Console 案件处置、投票提交和作者删除不在该页。点赞 / reaction 无专属 intent。WebOS 窗口与 Dock 仅检查兼容入口，详见[正式论坛](../features/forum-public-app.md)

## forum 公开分类

- 分类直链：`/forum/category/:categoryId` 直链在公开壳层下打开时，会直接进入公开分类阅读页，而不是回到桌面 `Shell`
- 路由收口：旧 `/forum?category=...` 链接继续兼容，但会稳定收口到 `/forum/category/:categoryId`，刷新后仍能恢复当前分类、排序与分页状态
- 分类上下文：公开分类页会展示分类标题、简介或兜底描述，以及帖子数等只读上下文；分类资料读取失败时会给出只读降级提示
- 分类异常态：不存在或不可访问的 `categoryId` 会给出公开壳层状态页，而不是静默回退到全部帖子或空白页
- 范围边界：公开分类只承载分类阅读；标签点击会继续回落到公开标签直达，进入公开详情后才允许登录后轻回应、两级回帖、点赞与 reaction；分类页自身不开放发帖、评论回复、点赞或其他桌面互动动作

## forum 公开搜索

- 搜索直链：`/forum/search` 直链在公开壳层下打开时，会直接进入公开搜索页，而不是回到桌面 `Shell`
- URL 回写：关键词、排序、时间范围与分页会稳定回写到 `q / sort / range / start / end / page`，刷新后仍能恢复当前搜索上下文
- 返回链路：从公开搜索结果进入 `/forum/post/:postId` 后，返回时会回到原来的搜索结果，而不是丢失到默认列表
- 外部 ID：公开搜索结果点击帖子、作者与详情内回跳时，`postId / userId` 继续保持字符串口径，不因大整数被前端当作 `number` 而打开失败
- 列表补查：公开搜索结果读取批量神评预览返回值时，帖子 ID 键不会再经 `Number(...)` 转回前端映射，避免大整数帖子出现“搜索结果可读但神评摘要丢失”
- 范围边界：公开搜索只承载关键词检索、时间范围过滤、排序分页与帖子详情阅读；标签点击会继续回落到公开标签直达，进入公开详情后才允许登录后轻回应、两级回帖、点赞与 reaction；搜索页自身不开放发帖、评论回复、点赞或其他桌面互动动作

## forum 公开标签

- 标签直链：`/forum/tag/:tagSlug` 直链在公开壳层下打开时，会直接进入公开标签阅读页，而不是回到桌面 `Shell`
- 标签 canonical：若通过旧中文标签名或其他非 canonical slug 打开公开标签页，当前会在读取成功后回写到稳定的 ASCII canonical 路径
- URL 回写：标签页的 `sort / page` 会稳定回写到 URL，刷新后仍能恢复当前标签上下文
- 返回链路：从公开标签列表进入 `/forum/post/:postId` 后，返回时会回到原来的标签结果，而不是丢失到默认列表
- 标签异常态：不存在或不可公开访问的 `tagSlug` 会给出只读状态页，而不是静默回退到全部帖子列表
- 标签跳转：公开列表卡片、帖子详情中的标签点击会统一跳到 `/forum/tag/:tagSlug`，不再停留在纯展示文本
- 结构化类型直达：公开列表卡片、帖子详情中的“问答 / 投票 / 抽奖”徽标当前会统一跳到 `/forum/question`、`/forum/poll` 与 `/forum/lottery`
- SQLite 本地稳定性：若本轮同时改到公开标签 slug 解析、仓储通用读查询或后台作业读取链路，宿主重启后需额外确认 `ShopJob / PostLotteryJob` 不再出现 `reader is closed / FieldCount when reader is closed`，并确认公开标签直链不会再触发 `near \"(\": syntax error`
- 范围边界：公开标签只承载标签上下文、帖子列表阅读、排序分页与帖子详情阅读，进入公开详情后才允许登录后轻回应、两级回帖、点赞与 reaction；标签页自身不开放标签关注、标签订阅、发帖、评论回复、点赞、投票或其他桌面互动动作

## forum 公开结构化类型直达

- 类型直链：`/forum/question`、`/forum/poll` 与 `/forum/lottery` 直链在公开壳层下打开时，会直接进入对应公开类型列表，而不是回到桌面 `Shell`
- 排序规范：类型页 `sort` 参数会按类型约束自动规范化；问答页仅接受 `newest / pending / answers`，投票页仅接受 `newest / hottest / votes / deadline`，抽奖页仅接受 `newest / hottest`，非法排序值会 replace 收口到对应默认值
- 分页规范化：类型页 `page` 会稳定回写到 URL；若直接打开越界页码，当前会 replace 收口到最后一页，而不是停留在空页 URL
- 返回链路：从公开类型列表进入 `/forum/post/:postId` 后，返回时会回到原来的类型结果，并保留 `sort / page` 上下文，而不是丢失到默认列表
- 类型跳转：公开列表卡片、帖子详情中的“问答 / 投票 / 抽奖”徽标会统一跳到对应公开类型列表，不再停留在纯展示徽标
- 范围边界：公开类型页只承载结构化帖子列表阅读、排序分页与帖子详情阅读，进入公开详情后才允许登录后轻回应、两级回帖、点赞与 reaction；类型页自身不开放提问、发起投票、参与抽奖、评论回复、点赞、投票提交或其他桌面互动动作

## docs 公开阅读

- 目录直链：`/docs` 直链在公开壳层下打开时，会直接进入公开文档目录，而不是回到桌面 `Shell`
- 详情直链：`/docs/:slug` 直链在公开壳层下打开时，会直接进入公开文档正文阅读，而不是要求先进入桌面文档应用
- 目录回跳：从 `/docs` 进入 `/docs/:slug` 后，返回时会回到原目录浏览态，并保持目录滚动位置，而不是回退成桌面窗口或异常丢失浏览态
- 来源返回：从 `/discover` 进入 `/docs/:slug` 后，详情页返回动作会优先回到 `/discover`，而不是退回 docs 默认目录
- canonical 与兼容路径：旧 `__documents__` 链接、非 canonical slug 与保留字冲突路径会继续落在公开 docs 壳层；普通文档会收口到 canonical 公共路径，不会误落到错误路由
- 可见文案：旧 `/wiki/doc/{id}` / `/docs/{id}` long 兼容路径只用于打开能力，公开 docs 详情、Flutter 文档上下文和桌面最近浏览不应把 long 数字路径当作可读标题或说明展示
- 公开浏览与作者流程分别核验。按[文档系统](document-system.md)检查作者入口、修订、固定页只读及失权后的行为，公开搜索不能绕过正文和附件权限。

## docs 公开搜索

- 搜索直链：`/docs/search` 直链在公开壳层下打开时，会直接进入公开搜索页，而不是回到桌面 `Shell`
- URL 回写：关键词与分页会稳定回写到 `q / page`，刷新后仍能恢复当前搜索上下文
- 返回链路：从公开搜索结果进入 `/docs/:slug` 后，返回时会回到原来的搜索结果，而不是丢失到默认目录
- 文档详情：搜索结果点击进入详情后，正文、元信息与只读边界保持和公开阅读一致，不误出现编辑、发布、回收站或版本历史入口
- 内链兼容：正文里的 docs 内链继续优先落在公开 docs 壳层；若命中保留字冲突，仍能通过兼容路径进入正确文档
- 范围边界：docs 公开搜索只承载关键词检索、结果分页与正文阅读，不开放分享入口、管理态筛选或其他桌面治理动作

## docs 公开分享入口

- 分享入口在 `/docs/:slug` 提供复制链接，核对读者的可见性和权限，作者入口另按协作专题验证。
- 复制结果：点击分享入口后，会复制当前公开文档的 canonical 公共链接，而不是桌面窗口路由、内部 API 地址或兼容重写前的旧地址；若详情由兼容路径或非 canonical slug 打开，当前也会先收口后再复制
- 反馈提示：复制成功与失败时，都有轻量反馈文案；失败不会打断当前阅读
- 搜索回跳：从 `/docs/search` 进入详情后执行复制，再返回，仍会回到原搜索结果，不会因为分享动作丢失浏览上下文
- 范围边界：只提供复制公开链接，不开放海报生成、社交卡片编辑、分享统计或其他治理能力
