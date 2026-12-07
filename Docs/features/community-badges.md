# 社区贡献徽章

> 社区徽章支持首次发布公开主题、首次公开回答获采纳和首次公开 Wiki 贡献获批，复用站内通知、个人主页展示和 Console 治理。[公开主题验收](../records/community-badges-first-topic-2026-12-07.md) · [回答采纳验收](../records/community-badges-accepted-answer-2026-12-07.md) · [Wiki 贡献验收](../records/community-badges-wiki-contribution-2026-12-07.md) · [能力专题地图](../planning/topics.md#incentives)

## 用户路径

| 用户 | 操作与结果 |
| --- | --- |
| 发布者 | 规则启用后成功发布符合资格的主题，收到一条徽章通知。个人徽章区显示获得时间、说明及仍可访问的来源，可选择在公开主页展示 |
| 回答者 | 启用后首次公开回答获有效采纳，收到徽章通知。可在本人主页选择展示，并沿有效来源回到获采纳的回答 |
| Wiki 作者 | 文档所有者亲自提交的稿件经他人审核应用后，首次形成匿名可读的正式贡献时获得徽章，可在本人主页选择展示 |
| 访客 | 在公开个人主页看到该用户主动展示且仍有效的徽章。只有来源仍能匿名阅读且满足该规则的来源条件时，才显示链接 |
| Console 管理员 | 在权限及租户范围内查看规则、授予状态和历史，填写原因后授予、撤销或恢复授予 |

每条规则从自身启用时点起统计，历史补发另行评审。徽章默认仅本人可见，由本人控制展示开关。管理员撤销后立即停止展示，恢复授予后由本人重新选择展示。来源失效时保留已获徽章并隐藏来源，管理员可按治理事实撤销。贡献徽章与商城 Badge / Title 分别保存和判定。[商城徽章和称号](./shop-product-effect-entitlement-fulfillment.md#f1-d-徽章与称号真实生效)

### 首次发布公开主题

`first-public-topic` 以主题提交的发布时间为准。作者需属于公开租户，主题在消费时已发布、启用且未软删除。按发布时间和 ID 选择当前可确认的首条合格主题，已授予记录保留原来源。[论坛公开可见性](./forum-tag-public-discovery-seo-design.md) · [主题发布入口](../../Radish.Service/Posts/PostService.Publish.cs)

### 首次公开回答获采纳

`first-public-accepted-answer` 以 `PostAnswerAcceptanceEvent` 的有效接受或替换为准。采纳事务写入 Main Outbox，消费者复核事件发生时间、回答作者、公开租户、问题当前采纳版本以及主题和回答的匿名可读性。消费者处理时若该次采纳已被撤销、替换或治理清除，跳过该任务。首次成功写入的有效采纳固定为该徽章的来源。

已获得的徽章在采纳后来被撤销、替换或隐藏时仍然保留。主页按原采纳事件复核来源，只在该事件仍有效且内容公开时提供回答深链。再次采纳同一回答会产生新事件，原徽章继续记录它获奖时的事实。[采纳事务](../../Radish.Service/ForumQuestionService.cs) · [来源复核](../../Radish.Repository/CommunityBadgeRepository.cs)

### 首次公开 Wiki 贡献获批

`first-public-wiki-contribution` 将 `WikiDocumentDraft.SubmittedBy` 与文档所有者匹配，并以不同操作者完成的 `Apply` 审核事件验证获批版本。协作者可编辑共享稿，首版按所有者亲自提交的贡献发放。审核应用与公开转换都必须发生在规则启用后；已公开文档在应用时满足公开条件，未发布或受限的文档等该获批版本形成 `Published + Public` 后才满足。

审核应用或治理操作使正文对匿名访客开放时，在同一事务写入 Main Outbox。审核与治理写入按同一文档顺序处理，任务记录对外开放时的正文与治理版本。消费时确认获批事件、所有者和当前匿名可读性。已授予后保留审核来源，主页只在文档当前匿名可读时返回公开 Slug，随后打开当前正式文档。[Wiki 作者协作](./wiki-author-contribution-collaboration-design.md) · [审核入口](../../Radish.Service/WikiDocumentService.Authoring.cs) · [公开治理入口](../../Radish.Service/WikiDocumentService.Governance.cs)

## 权威数据与并发

| 数据 | 持久化约束 |
| --- | --- |
| 徽章定义 | 稳定键、双语展示名、图标、规则版本和启用状态。规则由代码登记，允许经过授权的运营动作分别启停 |
| 授予记录 | Main 保存租户、用户、徽章键、来源、授予时间、展示开关、撤销状态和版本。`TenantId + UserId + BadgeKey` 唯一。保留同一记录的撤销状态，使迟到任务无法恢复已撤销的徽章 |
| 采纳来源 | `CommunityBadgeAnswerSource` 按授予 ID 保存对应的采纳事件 ID。人工初次授予没有来源记录 |
| Wiki 来源 | `CommunityBadgeWikiSource` 按授予 ID 保存文档和获批审核事件，公开资料只返回当前可匿名读取的文档 Slug |
| 审计记录 | 授予、撤销、恢复、规则启停均记录操作、操作者、原因、时间及版本。后台原因只进入授权的 Console 读面 |

写入授予状态、来源、审计和通知 Outbox 在同一个 Main 事务中完成，消息库继续由现有通知任务消费。每次有效授予使用可复算的通知业务键，重放不会重复通知。Console 更新使用期望版本，冲突时重新读取当前状态。规则停用仅停止该规则的自动授予。

## 接口与页面

- 本人通过 `CommunityBadge/GetMine` 和 `SetVisibility` 读取徽章和修改展示偏好，账户来自鉴权上下文。公开资料仅附加有效且主动展示的徽章，API 避开内部授予 ID、操作人员、审计原因和未公开来源。
- Console 在用户详情按徽章提供查看、授予 / 撤销及规则管理。管理读接口和规则写入通过 `badgeKey` 指定规则，省略时兼容首条公开主题规则。服务端每次复核目标租户和当前版本，用户和规则历史各按徽章返回最近 100 条操作。
- Web 在本人资料加入徽章管理区，在公开主页复用现有页面结构展示。PC 和 mobile 支持加载、空态、冲突和撤销状态。新增接口和类型由 `@radish/http` 统一导出，通知复用 Growth 分类及现有个人主页目标，通知正文只使用徽章名。
- Main 采用有序迁移，覆盖新库、原有 SQLite 和 PostgreSQL 反复应用及只读校验。已有商城权益和用户数据无需转换。[迁移入口](../../Radish.DbMigrate/SchemaMigrationDefinition.cs) · [Console 权限治理](../guide/console-permission-governance.md)

## 验收与分期

| 检查 | 完成标准 |
| --- | --- |
| 自动授予 | 每人每条合格规则获得一枚，事务回滚、规则停用、历史投递及非公开内容不产生授予。并发评估、人工授予和任务重放受相同的唯一约束 |
| 权限与撤销 | 跨租户、无权限和陈旧版本操作被拒绝，授予与撤销记录原因，已撤销徽章不会被迟到任务恢复。授权恢复时生成独立历史 |
| 展示与来源 | 新授予默认仅本人可见；本人切换后公开页同步。关闭展示、撤销和内容转为非公开后，访客只能读到当前允许的信息 |
| 开发验证 | 通过 SQLite、隔离 PostgreSQL 定向回归、解决方案构建、受影响的 Web 类型检查与权限矩阵；获准启动后复核 PC / mobile 的发布、通知、展示及撤销 |

三个首发规则交付后，按提案顺位进入第三方 API Key；农场 / 牧场和受信插件继续排队。[提案顺位](../planning/community-platform-next-proposals.md#推进顺位)
