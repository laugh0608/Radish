---
maintenance: living
---

# 标识体系与社区联邦长期路线

> 状态：已确认方向，User / Post 首批 PublicId 已进入运行时契约
>
> 最后更新：2026-12-23（Asia/Shanghai）
>
> 关联文档：
>
> - [开发路线图](/development-plan)
> - [未来规划 / Backlog](/planning/backlog)
> - [开发框架说明](/architecture/framework)
> - [用户身份语义与公开索引](/architecture/user-identity-semantics)
> - [多租户隔离实施与审计](/architecture/tenant-isolation)

## 1. 文档结论

Radish 当前运行时仍保留多租户与 Snowflake 相关实现，但长期方向已经明确调整为：

1. 不再把 `Snowflake long` 视为长期统一对象标识方案
2. 不再把“租户”视为未来社区产品的核心公共语义
3. 未来公开社区与联邦能力以“公开域名 / 部署实例”为节点边界
4. 标识体系正式拆分为 `InternalId / PublicId / FederationId`

本页用于定义长期原则与迁移方向，不要求当前批次立即落地全部实现。

## 2. 当前事实

- 当前大多数核心实体仍以 `RootEntityTKey<long>` 作为数据库主键基础。
- `Post.PublicId` 已作为公开 forum 详情首批试点；`User.PublicId` 已作为公开主页和公开榜单跳转首批试点。
- [公开主页标识](user-identity-semantics.md#profile-identifiers)按用途区分。统计、帖子和评论查询优先使用公开标识。屏蔽与解除屏蔽使用公开标识，关注和私聊仍使用内部用户 ID 字符串。
- `User.PublicIndex` 与 `DisplayHandle` 已作为用户公开展示、人工辨识、提及搜索和榜单展示的首批可读索引；后续 `1000` 之后可由 Console 维护靓号保留列表 / 规则并让普通注册分配跳过；它们不是公开路由主键，也不是未来联邦对象 ID。
- API 与 SignalR 已经因为前端 `Number` 精度边界，将 `long / long?` 统一按字符串传输，说明 `long` 作为前端公开标识已出现契约失配。
- forum 公开直链已在当前主线中出现过真实故障：`/forum/post/:postId` 因前端把 Snowflake 大整数按 `Number` 解析，导致帖子实际存在却被误判为“不存在”。
- 现有 `Snowflake.WorkId / DataCenterId` 仍承担宿主内唯一 ID 生成职责，但它依赖部署编号、时钟与环境纪律，不适合继续扩展为长期公共身份方案。
- 现有多租户隔离、`TenantId` 与相关 QueryFilter 仍是当前系统的重要数据隔离机制，短期不应粗暴移除。

## 3. 目标与非目标

### 3.1 长期目标

- 建立可持续的对象标识体系，使数据库主键、前端公开标识、未来联邦对象 URI 不再耦合为同一个字段。
- 让公开社区、移动端、多壳层与未来联邦都建立在稳定字符串标识之上，而不是继续暴露内部 `long`。
- 为未来社区联邦保留标准协议所需的稳定对象 URI、本地对象与远端对象区分、节点级治理能力。

### 3.2 当前非目标

- 当前阶段不启动全量主键迁移。
- 当前阶段不启动完整 `PublicId` 全量 rollout；`User / Post` 首批不代表 `Comment / Attachment / WikiDocument / Channel / Notification` 已全部切换。
- 当前阶段不启动 ActivityPub / WebFinger / 联邦收发实现。
- 当前阶段不删除现有 `TenantId`、`ITenantEntity`、多租户过滤与相关数据库结构。
- 当前阶段不把聊天室、商城、支付、后台治理等全部纳入联邦范围。

## 4. 标识体系分层

### 4.1 `InternalId`

`InternalId` 是数据库内部主键，只承担本地存储与高性能关联职责。

约束：

- 面向数据库、仓储与服务内部使用
- 不直接暴露给前端、公开 URL、第三方协议或联邦对象
- 优先追求 join、索引与写入性能，而不是可读性或公开稳定性

长期推荐：

- 类型：`bigint / long`
- 生成方式：数据库 `sequence / identity` 优先
- 对现存 Snowflake 主键实体，允许在过渡期继续保留，但不再作为未来统一方向扩散

风险判断：

- `bigint` 容量在现实工程尺度下可视为不会用尽
- 它真正的边界不是容量，而是不能再被当成对外公开身份

### 4.2 `PublicId`

`PublicId` 是面向前端、API、公开链接、跨端对象定位与日志排障的稳定字符串标识。

约束：

- 所有对外核心聚合最终都应提供 `PublicId`
- 前端路由、SignalR 契约、REST DTO、公开分享链接最终以 `PublicId` 为主
- `PublicId` 必须与 `InternalId` 解耦，允许后台内部换主键策略而不破坏外部契约

目标形态：

- 逻辑格式：`<type_prefix>_<encoded_body>`
- 示例：`usr_01JV2X6D8S8P4S9T4E4N8M5C0A`
- `type_prefix` 用于跨域日志、调试与人工辨识，例如 `usr / pst / cmt / att / chn`
- `encoded_body` 使用固定长度、大小写规则稳定的可排序字符串

推荐底层标准：

- `UUIDv7`
- 推荐编码：固定长度 `Base32`（Crockford 风格）或等价稳定编码
- 推荐保证：全局唯一、按时间近似有序、大小写规则固定、禁止依赖数据库自增泄露内部规模

当前实现状态：

- `Post.PublicId` 使用 `pst_` 前缀作为公开帖子标识。
- `User.PublicId` 使用 `usr_` + UUIDv7 `N` 格式十六进制编码，示例：`usr_019ea76872bf787981ad3e9d3c6a3417`。
- User 首批要求唯一索引、旧用户回填和公开路由规范化；不替代 `User.Id` 内部主键。
- `User.PublicIndex` 使用 `long / Int64` 持久化，普通用户从 `1000` 起分配但跳过已配置靓号保留段，`1-999` 固定保留；`DisplayHandle` 由 `DisplayName#PublicIndex` 派生，只用于可读展示、搜索和排障。

实施建议：

- 数据库存储可采用固定长度字符串列并建立唯一索引
- 外部契约直接使用 `PublicId`
- 是否将 `type_prefix` 一并持久化，可按实际索引与可读性权衡决定；逻辑上 `PublicId` 仍以完整字符串形式对外承诺

风险判断：

- `PublicId` 不存在随业务增长而“越变越长”的问题
- 采用 `UUIDv7` 时，在现实产品寿命内可视为不会用尽
- 真正需要治理的是编码规范、唯一索引、线程安全实现和前缀口径一致性

### 4.3 `FederationId`

`FederationId` 是面向未来联邦协议的对象规范标识，语义上不等同于数据库主键，也不等同于本地 `PublicId`。

目标形态：

- 本地对象：规范 URI，例如 `https://node.example/users/alice`
- 远端对象：保留其原始 canonical URI
- Actor 标识可扩展为 handle 视图，例如 `@alice@example.com`

约束：

- `FederationId` 以 URI / 域名归属为核心，不以本地数据库主键为核心
- 远端对象进入本地系统后，不应重新发明一个替代其 canonical URI 的“伪主键”
- 本地 `PublicId` 可作为 URI 的一部分，但不能取代 URI 的联邦语义

## 5. `UUIDv7` 选型结论

### 5.1 对比结果

| 方案 | 优点 | 主要问题 | 结论 |
| --- | --- | --- | --- |
| `Snowflake / 类 Snowflake 64 位整数` | 短、索引友好、近似递增 | 依赖节点编号与时钟；前端精度差；容易把内部主键继续外溢 | 不再作为长期统一标识方案 |
| `ULID` | 字符串较短、可排序、可读性好 | 非通用标准；不同语言库的单调实现口径不完全一致 | 可作为备选，不作为首选 |
| `KSUID` | 可排序、碰撞概率极低 | 更偏社区方案，跨语言与通用工具链自然度不如 UUID 家族 | 可研究，不作为首选 |
| `NanoID / CUID2 / 自研短 ID` | 外观灵活、URL 友好 | 规范与长期维护成本更高，不适合成为核心统一协议 | 不作为核心标准 |
| `UUIDv7` | 标准化方向明确、按时间可排序、跨语言生态稳定、适合公共字符串标识 | 比 `bigint` 索引更大；会暴露粗粒度创建时间；实现需保证单调与线程安全 | 作为 `PublicId` 底层标准首选 |

### 5.2 选择 `UUIDv7` 的原因

- 它更适合作为对外长期对象标识，而不是继续把数据库内部主键外露。
- 它兼顾标准化、可排序与跨语言支持，适合未来移动端、多客户端与联邦扩展。
- 它不需要像 Snowflake 一样把部署节点编号变成长期运行前提。

### 5.3 `UUIDv7` 的边界与隐患

- 它包含时间信息，外部可推断对象大致创建时间，不适合把“创建时间绝对不可观察”作为前提的对象。
- 它的索引和存储体积大于 `bigint`，因此更适合作为 `PublicId` 而不是数据库内部热点主键。
- 若实现要求严格单调，需要选用支持 monotonic 行为且线程安全的生成器。
- 在 SQLite、PostgreSQL 等不同数据库上，需要提前统一字符串编码与比较规则，避免大小写和排序口径漂移。

### 5.4 会不会“算尽”

- `UUIDv7` 基于 `48` 位毫秒时间戳与额外随机位。
- 时间覆盖范围在现实工程尺度内可视为极其充足，可覆盖约数千年量级。
- 结合随机空间与正确实现，现实产品寿命内可视为不会因容量而失效。

结论：

- `UUIDv7` 不应被理解为“绝对无限”，但在 Radish 的现实生命周期内可视为不会算尽。

## 6. 租户语义的长期调整

### 6.1 当前结论

- 当前多租户实现继续保留，作为数据库隔离、查询过滤与历史兼容能力。
- 未来社区产品的公共语义不再以“租户”为中心组织。

### 6.2 长期口径

- 面向用户、公开页面与联邦协议时，优先使用 `instance / node / space / group / category` 这类语义。
- `tenant` 降级为当前实现阶段的数据隔离细节，而不是未来社区产品主语。
- 新文档、新功能命名和新协议设计中，避免把 `tenant` 当作“社区节点”或“公开空间”的同义词。

### 6.3 与现有实现的关系

- 当前 `TenantId`、`ITenantEntity`、QueryFilter、多租户日志与权限链路继续有效。
- 后续若社区产品逐步从“多租户语义”转向“单公开社区 + 联邦节点”，应优先做语义收敛，而不是先粗暴删除数据库字段。
- 长期若确需保留多租户能力，它也应服务于内部部署形态、托管模式或特定合规场景，而不是占据默认社区语义。

## 7. 联邦节点边界

Radish 未来联邦的最小公共节点定义为：

- 一个公开域名 / 一个部署实例 / 一套对外 HTTPS 能力

明确不采用以下口径作为默认联邦节点定义：

- 一个 `Tenant`
- 一个数据库
- 一个组织机构编号
- 一个本地后台分区

原因：

- 联邦协议天然围绕域名、HTTPS、签名、WebFinger 和对象 URI 运转。
- `TenantId` 与公开域名没有天然一一对应关系，混用会导致 URI、权限与治理边界混乱。

## 8. 联邦范围建议

### 8.1 未来优先考虑联邦的对象

- 用户公开身份
- 帖子 / 主题 / 文档等公开内容
- 评论 / 回复
- 关注关系
- 点赞 / Reaction
- 删除 / 封禁 / Tombstone 等状态传播

### 8.2 暂不纳入首批联邦的对象

- 商城
- 订单 / 资产 / 支付
- 后台治理数据
- 内部审计日志
- 大多数站内通知
- 实时聊天室

### 8.3 协议方向

- 公开社区对象联邦优先按 `ActivityPub + WebFinger` 方向预留
- 实时聊天若未来需要跨节点互通，应作为独立议题评估，不与公开社区联邦强行混用

## 9. 迁移原则

### Phase A：先冻结外部 `long`

- 新接口不再继续扩大公开 `long` 主键暴露面
- 新增核心聚合时优先预留 `PublicId`
- 公开路由、分享链接、通知 `extData`、窗口参数、深链查询参数中的对象 ID，当前一律按字符串解析、传递和回写
- forum 当前主线里如果服务端通过内部 `JsonSerializer` 直接拼导航 `extData`，也必须显式把对象 ID 写成字符串，不能误以为 API / SignalR 的全局 `long -> string` converter 会自动覆盖这类内部 JSON
- 当前执行策略不是“立刻把外部契约全量切到 `PublicId`”，而是先把仍保留 `LongId` 的外部边界收口为字符串安全过渡契约
- `2026-05-07` 已确认的首批治理面包括：通知 `extData`、window `appParams` / deep link、公开 DTO / 路由参数 / 回跳参数、`Profile / Shop / Wiki / Forum / Public Forum` 与 Console 用户 ID 入口；这些边界禁止提前 `Number(...)`
- `2026-06-01` Console 用户 ID 入口已按该口径回拉：当前用户、个人资料和用户列表的 `VoUserId / uuid` 保持字符串传递，避免后台展示或调账动作因 JavaScript 大整数精度丢失指向错误用户；后续应补自动化检查，防止 Console / Flutter / Web 外部 LongId 回到 `number` 类型
- `2026-06-02` 已补首批自动化守护：`npm run check:long-id-safety` 扫描 Console / Web / Flutter 高信号外部 ID 边界，并纳入 `validate:identity`，用于阻止外部 LongId 回到纯 `number / int` 或提前数值化转换；该脚本已兼容 Windows 与 macOS / Linux 验证入口
- `2026-06-02` 第二轮内部会话审计已完成：`radish.client` 的 `userStore / authBootstrap / tokenClaims / authSession` 等登录会话状态中，当前用户和租户 ID 以字符串保存和传递，避免工作台登录回流、个人资料和商城链路把外部 UserId 拉入 JavaScript 精度域
- `2026-06-02` Flutter LongId 安全扫描已扩展到 Dart map 读取、`int.parse / int.tryParse`、`_readInt / readInt`、`as int` 与 `toInt()` 等回潮形态
- `2026-06-03` 第三轮外部 ID 契约审计已收口：`radish.client`、`radish.console`、`@radish/ui` 和 Flutter 仓储中的高信号外部 ID 继续收敛为字符串，LongId 守护补充 `string | number` 联合类型、小写 ID 声明和业务上下文参数扫描
- `2026-06-03` Console 角色授权链路已纳入 Phase A：`RoleId / ResourceId / ApiModuleId`、授权快照、资源树、接口预览和保存请求均按字符串传递，前端不得把这些授权对象 ID 转成 JavaScript `number`
- `2026-06-04` LongId 自动化守护已补授权资源 ID 集合扫描：`resourceIds / voGrantedResourceIds / selectedResourceIds` 等集合不得声明为 `number[]`、`string[] | number[]`，也不得通过 `.map(Number)` 批量数值化
- `2026-06-06` Flutter 背包来源订单 / 商品、Console 商品 / 订单 / 胡萝卜流水排障 URL 状态继续纳入 Phase A：外部对象 ID 查询参数、来源返回和业务上下文字段都按字符串传递，禁止通过 `int.tryParse`、`Number(...)` 或 `.map(Number)` 数值化；forum 旧 LongId 公开详情加载后刷新 canonical 到 `VoPublicId` 属于 `Post` 既有 PublicId 试点守护，不代表启动完整 `PublicId` 全量迁移
- `2026-06-07` Flutter 商品购买、余额展示、订单 / 背包来源回流和 Console 商品 / 订单 / 用户 / 胡萝卜流水排障继续按字符串 LongId 传递；公开 forum 详情、公开集合页和结构化数据优先使用已有 `Post.PublicId` 与 canonical 口径，当日 docs / shop / user 尚未进入 PublicId 首批，不代表启动完整 `PublicId` 全量迁移
- `2026-06-08` User 公开主页进入 PublicId 首批：`/u/:identifier` 同时支持 `usr_...` 与旧 LongId 字符串，前端加载成功后规范化到 `/u/usr_...`；公开榜单用户项输出 `VoUserPublicId` 并优先用于跳转。当时公开帖子 / 评论 / 统计等内部接口仍使用 `VoUserId` / LongId 字符串，不把 `usr_...` 误传给内部接口。
- 上述冻结要求不是“远期优化建议”，而是当前主线稳定性约束；forum 公开阅读链路已经因大整数精度丢失发生过真实回归

### Phase B：核心聚合双标识

- 对 `User / Post / Comment / Attachment / Channel / Notification / WikiDocument` 等核心聚合增加 `PublicId`
- 外部 API、前端路由、分享链接、实时消息契约逐步切向 `PublicId`
- 仓储与联表暂时仍可基于 `InternalId`
- `P3-2` 试点已先从 `Post` 落地：新帖生成 `pst_` + UUIDv7 编码体，`PostVo` 并行暴露 `VoPublicId / VoId`，forum 公开路由、分享 canonical、通知 `extData`、浏览历史 routePath 和窗口参数优先支持 `postPublicId`，同时保留旧 `postId` 兼容；当时 `User / Product / WikiDocument / Comment` 暂不扩面，后续 `P3-10-B3` 已单独完成 User 首批
- `P3-4` 留存回流验收已把“公开分享 / 通知 / 最近阅读 / 我的轻回应回到 WebOS 或 Flutter forum 详情”的当前契约收口为：`postPublicId` 优先，旧 long `postId` 只作为字符串 fallback，且普通用户可见文案不再展示长帖子 ID、评论 ID 或旧 long 路径。Flutter forum detail 进入真实详情后，应使用服务端返回的内部 `VoId` 调评论、轻回应和定位接口，不把 `PublicId` 误传给内部接口。docs / shop 仍不纳入本轮全量 `PublicId` 迁移，旧 long 路由只保留打开兼容，页面标题、描述和最近浏览展示不得把 long ID 当作可读内容。
- `P3-10-B3` 已从 `User` 落地首批：`User.PublicId` 生成 `usr_` + UUIDv7 十六进制体，`UserVo / UserPublicProfileVo / LeaderboardItemVo / UnifiedLeaderboardItemVo` 暴露公开标识；`User/GetPublicProfile` 支持 PublicId 与旧 LongId 双读；`/u/:identifier` 和榜单用户跳转优先使用 PublicId，旧 LongId 只保留兼容读取。
- `P3-10-B9` 已补用户公开索引首批：`User.PublicIndex` 持久化并唯一，公开资料、榜单、关系链、提及搜索和 Console 排障展示 `DisplayHandle`。`P3-12-B6` 后登录凭证固定为邮箱 + 密码，`LoginName` 已从当前实体、注册 / 登录、Bootstrap、普通 DTO 和新库 schema 退场，不进入公开搜索或公开页面展示。后续靓号保留只影响 `PublicIndex` 自动分配池和人工治理，不改变 `PublicId` 的稳定公开路由职责。

### Phase C：联邦前置准备

- 区分本地对象与远端对象
- 为公开对象建立 canonical URI
- 预留 `Inbox / Outbox / DeliveryQueue / Signature / Retry / Tombstone`

### Phase D：再评估内部主键生成策略

- 当 `PublicId` 已成为外部主契约后，再决定是否把现有 Snowflake 内部主键逐步替换为数据库 `sequence / identity`
- 内部替换不应再牵动前端与公开协议

## 10. 当前执行要求

- 当前主线仍以 [当前进行中](/planning/current) 与 [第二开发阶段：社区深化与多端化](/planning/phase-two-community-multiplatform) 为准。
- 本页确立的是长期方向，不构成“当前立刻开工”的指令。
- 但在当前主线范围内，凡是新增或补洞公开 forum 阅读入口、通知跳转、个人回看回跳或其他外部导航参数时，都必须优先满足“外部 ID 不再按前端 `number` 使用”的前置治理要求。
- 当前已确认的直接相关入口包括：公开 `/forum/post/:postId` 直链、论坛通知 `extData` 跳转、个人主页浏览记录 `routePath / targetId` 回跳、我的轻回应回看，以及桌面 / Flutter forum 窗口参数和深链解析；这些入口必须按 `postPublicId -> 旧 postId 字符串 fallback` 的顺序消费。
- 后续若正式启动 `PublicId` 改造或联邦预研，必须先更新路线图、当前进行中与对应专题设计文档。
