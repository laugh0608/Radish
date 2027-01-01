# 数据库总览

本文提供 Radish 当前数据库拓扑、逻辑库职责与协作边界，重点回答“现在有哪些库、分别干什么、配置从哪来”。

字段级细节、迁移流程与配置覆盖规则请分别查看：

- [数据库连接管理](/guide/database-connection)
- [数据库结构变更协作口径](/guide/database-schema-change-governance)
- [配置管理](/guide/configuration)

## 1. 当前逻辑库划分

正式数据库 provider 仅支持 PostgreSQL 与 SQLite。业务连接和分库租户由 SqlSugar 管理；OpenIddict 使用 EF Core，Hangfire 使用各自的存储 provider。枚举中保留其他数据库的历史数值以兼容配置 / 数据标识，但启用或使用时会在连接前明确拒绝，不会自动改用 SQLite。依赖采用 `SqlSugarCoreNoDrive` 与显式 PG / SQLite 驱动，仍包含 SqlClient / SNI 传递资产，不能据包内存在驱动推定产品支持该数据库。

共享配置 [`appsettings.Shared.json`](../../appsettings.Shared.json) 当前定义了四个逻辑库连接：

| ConnId | 默认本地类型 | 默认连接串名 | 主要职责 |
| --- | --- | --- | --- |
| `Main` | SQLite | `Radish.db` | 核心业务数据 |
| `Log` | SQLite | `Radish.Log.db` | 应用与 SQL 日志落库 |
| `Message` | SQLite | `Radish.Message.db` | 通知 / 消息相关数据隔离 |
| `Chat` | SQLite | `Radish.Chat.db` | 频道 / 私聊、消息搜索、消息回应、置顶、成员已读游标与可靠 Chat 任务 |

除此之外，部署态还包含两个独立 PostgreSQL 数据库：

- `OpenIddict`：OIDC 客户端、授权、Scope 与 Token，由 EF Core provider-specific migrations 管理。
- `Hangfire`：后台任务调度与执行状态，由 Hangfire provider 管理，不纳入业务库 `RadishSchemaVersion` ledger。

## 2. 宿主与数据库关系

- `Radish.Api`
  - 消费共享 `Databases` 配置
  - 负责绝大多数业务写入与读取
- `Radish.Auth`
  - 复用共享数据库配置中需要的业务 / 日志能力
  - 另外维护独立 `OpenIddict` 数据库
- `Radish.Gateway`
  - 不承载业务数据库
  - 主要负责路由转发、门户与统一入口
- `Radish.DbMigrate`
  - 是业务库 schema ledger 和 OpenIddict migration 的唯一正式写入口
  - 执行 `doctor → apply → verify`，成功后 API / Auth / Gateway 才能启动

## 3. 本地默认形态

当前默认本地开发走 SQLite，特点是：

- 无需先安装 PostgreSQL
- 连接配置直接由共享 `Databases` 节提供
- 切换到 PostgreSQL 时，优先保持 `ConnId` 不变，只覆盖 `DbType` 与连接串

注意：

- `Radish.db`、`Radish.Log.db`、`Radish.Message.db`、`Radish.Chat.db` 是当前默认连接串名
- 实际落盘位置以最终运行时的连接串和宿主解析结果为准
- 如果本地或部署环境通过 `appsettings.Local.json` / 环境变量覆盖了连接串，应以覆盖后的配置为准

## 4. 当前数据库相关协作约定

### 主库标识

- `MainDb` 当前默认为 `Main`
- 新增连接时，不要擅自重定义 `MainDb` 语义

### 多库边界

- 社区徽章、第三方 API Key 和农场使用 Main 有序迁移 `20261207_026…030`。徽章异步投递复用 Main Outbox，通知仍写入 Message。API Key 从 OpenIddict 读取应用资格，在 Main 管理授权、凭据验证值、配额和审计。农场在 Main 一并提交地块、玩法库存与操作流水。[迁移定义](../../src/Radish.DbMigrate/SchemaMigrationDefinition.cs)
- `Log` 作为共享日志库，不要把它当普通业务库使用
- L3-A 新增 `runtime_log_event` / `runtime_log_rejection_bucket`，由 Log scope 的 `20261105_023_runtime_log_ingest` migration 管理；不继承旧分表与业务软删除。默认关闭接收，既有日志 / 审计表保留，配置与本地验证边界见[接收入库方案](../features/unified-logging-l3-ingest-plan.md)
- `Message` 与 `Chat` 的存在，意味着高频消息类数据已经开始按职责隔离
- 需要新增独立逻辑库前，应先确认是否真有性能、数据生命周期或边界隔离需求

### 配置来源

数据库连接的推荐覆盖顺序仍然是：

1. `appsettings.Shared.json`
2. 宿主 `appsettings.json`
3. 宿主 `appsettings.Local.json`
4. 环境变量

### 结构真相源

- Main / Log / Message / Chat：实体当前模型 + 有序 Radish migration + 每库 `RadishSchemaVersion` ledger。
- OpenIddict：`AuthOpenIddictDbContext` + SQLite / PostgreSQL 独立 migration assembly 与 snapshot，承载 OIDC 数据、`WebAuthSessions` 加密凭据和 `WebAuthLogins` 短效登录事务。旧 `EnsureCreated` 库按初始迁移模型检查并补记基线，后续表由增量迁移创建。[普通 Web 会话](../features/auth-session-overnight-recovery-plan.md#web-session-repair)
- Hangfire：Hangfire provider 自有 schema。
- 已发布 migration 不得原地修改；已有正式库不再依赖 Code First、宿主启动或删除数据库修复结构。

详细规则见 [数据库结构变更协作口径](/guide/database-schema-change-governance) 与 [OpenIddict 数据库与迁移](/guide/authentication-openiddict-database)。

## 5. 建模与查询相关规则

### 软删除

- 业务数据优先使用软删除
- 实体需实现 `IDeleteFilter`
- 删除时应记录 `DeletedAt`、`DeletedBy`
- Main 库的 `20261201_025_forum_post_list_covering_index` 有序迁移在 `idx_post_forum_list` 原键序末尾补齐 `IsEnabled`，使默认列表计数能使用覆盖索引。已有库通过账本 `apply` 更新，`verify` 核对索引结构。[迁移验收](../records/forum-count-index-probe-2026-12-01.md#迁移验证)

### 多租户

- 字段级：`ITenantEntity`
- 表级：`[MultiTenant(Tables)]`
- 库级：`[MultiTenant(DataBases)]`

### 手写 SQL 的物理标识符

- 论坛互动人查询、帖子 / 评论点赞更新和通知摘要等手写 SQL 通过 `RepositorySqlHelper` 读取实体表列映射，再遵循 PostgreSQL `PgSqlIsAutoToLower` 配置生成带引号的物理标识符。通知摘要按 Message 连接配置复用 SQL 文本，每次独立绑定租户、用户和软删除条件，在同一条查询中读取权威状态并汇总未读分组。[通知摘要读路径](../features/notification-center-deepening.md#notification-inbox-read)
- 结构迁移仍须通过数据库元数据确认真实表列名；不要用统一改名或重建生产表掩盖查询映射问题。相关修复不修改现有表或数据，SQLite / PostgreSQL 测试范围见[部署反馈记录](../records/test-deployment-maintenance-2026-09-19.md)。

### Service / Repository 分层

- Repository 返回实体
- Service 对外返回 DTO / Vo
- Service 层禁止直接绕过仓储去访问 `_repository.Db.Queryable`

## 6. 当前文档缺口说明

仓库现在已经有数据库配置与变更治理文档，但还没有独立的 ERD / 关系图手册。  
因此当你需要进一步确认领域模型时，建议顺序是：

1. 先看本页确认逻辑库边界
2. 再看 [`Radish.Model`](../../src/Radish.Model) 中的实体与 ViewModel
3. 最后回到对应领域专题文档核对业务语义

## 相关文档

- [数据库连接管理](/guide/database-connection)
- [数据库结构变更协作口径](/guide/database-schema-change-governance)
- [OpenIddict 数据库与迁移](/guide/authentication-openiddict-database)
- [时间语义与业务自然日](/guide/time-semantics)
- [开发规范](/architecture/specifications)
