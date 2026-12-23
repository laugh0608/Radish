---
maintenance: living
status: open
---

# 未来规划 / Backlog

这里只收录尚未启动的增量。触发条件出现后，先复核现状、用户收益、契约边界、失败恢复与验证方式，选中后移到[所属专题](topics.md)，由[当前进行中](current.md)排序。既往阶段见[归档](archive.md)，工程改进见[独立候选清单](engineering-improvement-candidates.md)。

## 社区与多端

| 剩余增量 | 复评条件与范围 | 恢复入口 |
| --- | --- | --- |
| 通知容量、分页总数、邮件通知 | 有真实容量压力、收件箱分页开销或明确离站触达需求时分别评估。按租户验证配额、退订与失败重试 | [通知](../features/notification-center-deepening.md) · [分页](community-platform-next-proposals.md#soft-delete) |
| 频道角色、撤回证据与更细聊天权限 | 有明确角色操作、保留期和审计需求，先区分本人消息、管理员处置与举报证据 | [聊天](../features/chat-app-index.md) |
| 投票、问答、抽奖继续深化 | 具体场景超出现有规则时单独评审，先核可见性、公平性和回滚影响 | [论坛](../features/forum-features.md) |
| 反刷、更多激励和宠物经济 | 先取得滥用证据或有可验证的社区价值，再定义奖励来源、上限、撤回与防重复发放 | [激励](topics.md#incentives) |
| 牧场、好友协作与农场调参 | 牧场需同时明确复访场景和产物用途。协作与调参另核权限、库存和审计 | [首个经营循环](community-platform-next-proposals.md#farm) |
| 结构化数据、SSR / SSG 等公开内容扩展 | 出现具体抓取、发现或首屏需求后核可见性、canonical 与失效策略 | [内容](topics.md#content) |
| PWA、离线缓存、Web Push、平板专属交互及计划外平台 | 有具体离线、系统通知或设备场景再定义权限与缓存清理。计划内桌面平台仍在发布准备期处理 | [多端](topics.md#experience) |
| 翻译管理 | 引入第三种语言、非开发人员维护或译文独立上线时，按 namespace、key、locale 和复数变体设计草稿、校验、权限、发布、缓存、回滚和回退 | [F3](../frontend/i18n-completion-governance.md) |

<a id="discovery-review"></a>

### 内容发现与轻量推荐复评

2026-12-23 核对现有实现后，建议先缩短“发现问题 → 参与回答”的路径。下表按社区参与价值、可复用能力和改动成本比较，均未进入实现。顺位见[当前进行中](current.md)。

| 候选 | 已有能力与用户收益 | 实施成本与条件 |
| --- | --- | --- |
| [公开发现](../features/discover-public-app.md)进入待解决问答 | 愿意回答的读者可少一次切换排序。PC 与 mobile 的问答链接当前均进入最新问答，论坛已有待解决优先排序 | 较低。复用论坛路由、列表及公开资格，先确认入口位置和文案 |
| 登录态轻量推荐 | `UserFollowService` 已有基于浏览、点赞、评论、关注作者和新鲜度的推荐排序。现有 `UserFollowPanel` 消费推荐、热门与最新 | 中等。先核对分发范围与详情可见性，再决定是否增加推荐说明或入口。匿名流仍保持统一时间序 |
| [牧场](community-platform-next-proposals.md#farm) | 可消耗农场库存，回访具体讨论的价值仍待验证 | 较高。需明确产物用途和复访动机，处理跨动作库存一致性及双库回归 |
| [受信插件](community-platform-next-proposals.md#plugins) | 可服务自部署站点的特定集成 | 较高。尚缺内建功能无法满足的真实用例，还需维护宿主兼容、权限与停用回退 |

**首选范围。** 建议在 Web 发现页的参与区增加“待解决优先”入口，保留原有最新问答和热门讨论入口。通过 `buildPublicForumPath` 生成 `/forum/question?sort=pending`，普通点击沿公共壳导航。只在[论坛类型流](../features/forum-public-app.md)读取问题，发现页不加请求、行为采集、个性化参数或新游标。

`PublicForumTypeFeed` 当前传 `sortBy=pending` 和 `questionStatus=all`。`PostRepository.QueryQuestionPostPageAsync` 先置顶，同一置顶级别内未解决在前，再按发帖时间倒序。已解决问题仍可能出现，已有回答也可能尚未采纳。入口和落地页应明确表达排序含义。若需要“只看未解决”，应另评状态筛选及 URL 恢复。

**验收。** 本轮仅用现有路由函数验证了默认、待解决优先首两页和回答数排序的 URL 生成与解析。实施后核对 PC / mobile、中英文、分享直达、详情返回与分页恢复。构造置顶已解决、未采纳但已有回答、禁用、删除和空列表样本，核对顺序、可见性和加载失败重试。原有匿名混合流的请求与翻页结果应保持一致。

**推荐扩展前的独立检查。** `UserFollowService` 的关注、最新和热门 / 推荐候选查询显式过滤发布与删除状态，未见与 `PostService` 详情相同的 `IsEnabled` 条件。这里只记录静态差异。先用隔离样本核对禁用、恢复、跨租户、双向屏蔽及分页总数，确认实际行为后再决定修复范围。[关系隔离](../features/circle.md#屏蔽与关系隔离)继续适用于登录态分发。

## 身份、知识与治理

| 剩余增量 | 复评条件与范围 | 恢复入口 |
| --- | --- | --- |
| 更多聚合 PublicId 及内部主键迁移 | 有外部契约需求时逐类核对历史补齐和消费者。外部标识稳定后再评估内部 sequence / identity 迁移 | [标识路线](../architecture/id-and-federation-roadmap.md) |
| 社区联邦与实例语义 | 明确互通对象和使用方后评估 canonical URI、本地与远端身份、队列、重试、ActivityPub / WebFinger，以及 tenant 与 instance / node / space 的边界 | [联邦](../architecture/id-and-federation-roadmap.md) |
| Console 扩展、共享接口与高风险设置 | 出现实例级管理需求后核权限中心、审计与二次确认。名称规则需先统一 Auth / API 契约，界面复用共享组件 | [权限](../guide/console-permission-governance.md) · [设置](../guide/system-settings-governance.md) |
| 本地镜像与重新导入覆盖 | 需要长期挂载、覆盖导入或出现真实来源冲突时定义写入权威、版本比较与回退。保持固定页只读 | [来源冲突](document-local-source-conflict-governance.md) |
| 第三方写入、SDK、Webhook 及更强身份确认 | 有具体调用方和高风险动作后单独评估授权、回调签名、短窗口重放、WebAuthn / OTP。保留既有支付口令和购买、转账幂等基线 | [开放平台](../features/open-platform.md) · [请求边界](../guide/password-transport-and-request-signature.md) · [可靠写入](../guide/write-operation-reliability-governance.md) |

## 平台与交付

- [Redis 深化](redis-cache-governance.md)等待多实例实时推送、在线状态、热点读或原子操作的实际压力，继续通过缓存抽象接入。
- [Gateway / BFF](../guide/gateway.md)等待稳定的多入口与明确聚合需求，先核授权、错误语义与回退。
- [受信插件](community-platform-next-proposals.md#plugins)等待具体使用方、扩展点和停用回退需求。
- 分发增强、完整可观测性平台、完整 Playwright / E2E 平台分别由产物交付、诊断缺口或重复回归成本触发。[平台与交付](topics.md#platform-delivery)维护相应验收入口。
