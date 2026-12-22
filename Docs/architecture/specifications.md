---
maintenance: normative
---

# 开发规范

- 养成一个好习惯，先写接口（IService），再写实现（Service）
- BaseRepository、BaseService、IBaseRepository、IBaseService 都已定义，提供完整的 CRUD 方法
- **重要**：简单 CRUD 操作直接使用 `IBaseService<TEntity, TVo>`，只为复杂业务逻辑创建专门的 Service
  - ✅ 推荐：`IBaseService<Category, CategoryVo>` 用于简单的分类查询
  - ❌ 避免：为每个实体都创建 `ICategoryService`，只是包装 BaseService 方法
  - ✅ 推荐：`IPostService : IBaseService<Post, PostVo>` 包含复杂的 `PublishPostAsync` 逻辑

## 语言标准与抽象质量约束

- 代码应尽量接近对应语言和框架的良好实践：C# 遵循清晰类型、异步边界、依赖注入和 LINQ / ORM 的常规表达；TypeScript / React 遵循明确类型、组件职责和 Hooks 常规；Flutter / Dart 遵循 Widget 组合、状态边界和异步模型的惯用写法。
- 禁止为了“看起来架构化”新增没有清晰业务语义的方法、类、Hook、工具函数或中间层。
- 抽象必须服务于真实复用、边界隔离、复杂度下降或跨模块契约稳定；如果只是转发参数、包一层同名调用或隐藏简单逻辑，应直接删除或合并。
- 命名必须表达业务意图和技术边界，避免 `handleData`、`processInfo`、`commonHelper`、`managerUtil` 这类空泛命名，也避免只有作者能理解的缩写。
- 方法应保持单一明确目的。一个方法同时处理读取、过滤、映射、持久化、日志和 UI 状态时，应按职责拆开；但不要拆成一串没有独立语义的私有小方法。
- 封装复杂逻辑时，应优先使用项目已有分层、统一客户端、仓储 / Service 基类、共享 UI 和语言标准库；不要另起一套平行工具体系。
- 对异常、空态、兼容和兜底逻辑要解释其业务原因。禁止层层增加不明意义的 fallback 来掩盖契约不清、数据模型错误或调用边界混乱。
- 新增公共方法、公共类型、组件 props 或 API 契约时，应能通过名称、类型和最少量注释看出用途；需要长篇解释才能理解的设计，应优先重构为更直观的边界。

## 运行时身份读取规范

- **禁止**在运行时代码中直接解析 `ClaimsPrincipal`，包括但不限于 `FindFirst(...)`、`FindAll(...)`、`ClaimTypes.*`、`User.IsInRole(...)` 以及手工读取 `"sub"`、`"jti"`、`"tenant_id"`、`"TenantId"`、`"role"`、`"scope"`。
- **允许的协议边界**仅包括：Auth Claim 签发、`/connect/userinfo`、JWT/OIDC 配置、统一身份标准化组件。
- **统一入口**：运行时代码统一通过 `CurrentUser` / `ICurrentUserAccessor`（迁移期可兼容 `IHttpContextUser` 外观）获取当前用户信息。
- **旧接口限制**：`IHttpContextUser.GetClaimsIdentity()`、`GetClaimValueByType(string)`、`GetUserInfoFromToken(string)` 视为历史逃逸口，不得新增使用。
- 详细设计与迁移顺序见 [身份语义收敛与 Claim 治理设计](/architecture/identity-claim-convergence) 与 [身份语义收敛迁移计划](/guide/identity-claim-migration)。

## 前端 API 客户端规范

### 统一使用 @radish/http 提供的 API 客户端

**禁止自定义 fetch/axios 封装**，所有 HTTP API 调用必须使用 `@radish/http` 提供的统一客户端。`@radish/ui` 只负责 UI 组件、消息提示与部分前端展示工具，不再承载通用 HTTP 客户端职责。

#### 基本使用

应用入口通过 `env.ts` 读取 `VITE_` 配置并初始化 `@radish/http`。业务按接口定义传入参数、授权要求和取消信号，保留服务端错误、追踪标识与本地化回退。示例和实际导出见 [HTTP 客户端](../frontend/http-client.md)。

#### 特殊场景：上传进度回调

需要监听上传进度时允许使用 `XMLHttpRequest`，正式实现统一维护在 `Frontend/radish.client/src/api/chunked-upload.ts`，不得在各页面复制。该例外仍必须遵守统一客户端契约：

1. 通过 `getApiClientConfig()` 获取 `baseUrl`、timeout、token、当前语言和消息翻译器。
2. 表单同时提交 `sessionId`、`chunkIndex` 与 `chunkData`，分片索引和内容必须与服务端会话契约一致。
3. 设置 `Accept: application/json`、`Accept-Language` 与可选 Bearer token，并支持 timeout、`AbortSignal`、网络失败和取消语义；分片上传属于非幂等写入，不得自动重试。
4. 成功与失败响应都按 `MessageModel` 解析，保留 HTTP status、`Code / MessageKey / MessageArguments / TraceId`，再构造统一的 `ApiResponseError`；不得只拼接 HTTP 状态文本。
5. 创建会话、查询、合并和取消等不需要上传进度的请求继续使用 `@radish/http`。

#### 禁止事项

- ❌ 禁止在 API 文件中自定义 `apiFetch` 函数
- ❌ 禁止直接使用 `fetch` 或 `axios`（除非有特殊需求并添加注释）
- ❌ 禁止在每个 API 文件中重复实现认证逻辑
- ❌ 禁止硬编码 API Base URL（使用环境变量）

## 附件与媒体资源规范

### 业务真值

- 附件类业务数据的唯一真值统一为 `attachmentId`，禁止把完整绝对 URL 作为数据库业务真值长期存储。
- `Attachment` 实体当前只持久化 `StoragePath`、`ThumbnailPath`、`BusinessType`、`BusinessId` 等存储与关联信息，不再把域名绑定进数据层。
- `Sticker`、`StickerGroup`、`Reaction`、`Product`、`ProductCategory`、`ChannelMessage`、`Order` 等涉及媒体的业务实体，统一通过 `AttachmentId` 或附件快照 Id 建模。

### 运行时 URL 派生

- `AttachmentVo.VoUrl` 与 `AttachmentVo.VoThumbnailUrl` 为运行时派生字段，不是数据库真值。
- 后端统一通过 `IAttachmentUrlResolver` 派生相对资源地址：
  - 原图：`/_assets/attachments/{id}`
  - 缩略图：`/_assets/attachments/{id}/thumbnail`
- 前端统一通过 `@radish/ui` 的 `resolveConfiguredMediaUrl()`、`buildAttachmentAssetUrl()` 等工具拼接当前 `baseUrl`，避免在业务代码里手写域名。

### 正文协议

- Markdown / 富文本正文的新写入与已迁移数据统一保存为 `attachment://{id}` 协议，而不是完整 URL；历史 `/uploads/**` 与旧域名绝对 URL 在完成迁移前只保留兼容读取。
- 如需记录显示变体或缩放信息，统一附加在 `#radish:` 元数据中，由 `buildAttachmentMarkdownUrl()` 生成、`parseAttachmentMarkdownUrl()` 解析。
- `MarkdownEditor`、`RichTextMarkdownEditor`、`MarkdownRenderer` 必须围绕该协议协同，禁止再次引入“编辑态存 URL、渲染态再猜测附件”的双口径。
- Markdown 文本链接必须统一通过 `sanitizeMarkdownLinkHref()` 校验：只允许 `http:`、`https:`、站内绝对 / 相对地址、query、anchor 与精确的 `attachment://<positive-id>`；危险或未登记协议在编辑态和阅读态均退化为不可点击文本。

### 部署边界

- `RADISH_PUBLIC_URL` 是部署公开入口、OIDC 与运行时配置的真相源，但不再是媒体业务真值。
- 采用 `AttachmentId / attachment://` 的数据更换域名时无需更新附件类字段；历史直链先按上传专题盘点迁移，再更新公开入口、反向代理和 OIDC 配置。
- 用户上传根目录不得通过 `/uploads/**` 静态直出；业务附件只通过 `/_assets/attachments/*`、受控下载或临时 token 路由读取，统一执行启用、删除、公开性和权限判定。
- `/uploads/DefaultIco/**` 只承载随版本发布的可信默认图标，不得扩展为用户文件的旁路入口。

## 代码质量标准

**单个源文件行数建议**：为保持代码可读性与可维护性，建议单文件控制在 **500-1000 行**；非必要不超过 **1000 行**。

当文件接近或超过上限时，优先考虑：
- 拆分为更小的模块/类/组件
- 提取自定义 Hooks（前端）或抽离 Service/Utility（后端/前端）
- 分离业务逻辑与展示逻辑，按功能拆分目录
- 对于必须保留同一服务类型的大型后端实现，可使用“**目录 + partial class**”按职责拆分，例如 `Radish.Service/Posts/PostService*.cs`；禁止继续把实现堆回单个超大文件

**文档篇幅治理**：固定文档按读者目标、阅读预算和文档类型控制篇幅。入口 / 索引建议不超过 `300` 行，硬上限 `500` 行；架构 / 规范 / 设计建议不超过 `600` 行，硬上限 `900` 行；专题深度文档建议不超过 `800` 行，硬上限 `1200` 行。详细规则见 [文档篇幅治理](../guide/document-governance.md)。

## 项目版本号规范

- `version.json` 是产品版本唯一人工决策入口。工作区、宿主、原生产物、锁文件、tag、镜像与发布记录按[版本治理](../guide/version-governance.md)核对。
- API 路径版本与产品日历版本分开管理。候选构建、测试轨道、正式发行和实际部署分别留证，已发布标识不可挪用。
- 发布、合并及回灌遵循[分支治理 ADR](../adr/0001-branch-and-pr-governance.md)，不得从版本号推断部署结果。

## 项目结构约定

工程清单、职责与用例接入见[开发框架](framework.md)。`Docs/` 维护规范与计划，`Frontend/` 包含四个 npm workspaces，`Clients/radish.flutter` 承载 Native，`Lib/radish.lib` 为 Rust 原生扩展。宿主与类库直接引用以 `Radish.slnx` 和各工程文件为准。

## 分层依赖约定

- `radish.client` 与 `radish.console` 各自维护路由、认证流程和状态，复用 `@radish/ui` 及 `@radish/http`。共享组件不能反向依赖业务应用。
- Gateway 使用 YARP 转发，上游身份由 Auth 管理，业务由 API 提供。宿主装配、配置与日志扩展按工程职责接入。`Radish.Common` 不依赖内部业务层。
- Controller 只注入 Service。简单 CRUD 复用 `IBaseService<TEntity, TVo>`，复杂用例定义专门的 IService 和 Service。Repository 返回实体，Service 映射 DTO / Vo，Controller 不暴露实体或匿名对象。
- Service 的数据访问必须经过 Repository。禁止直接持有 `ISqlSugarClient` 查询或更新，也禁止通过 `_repository.Db.Queryable` 或 `_repository.DbBase.Queryable` 绕过仓储。
- 先检查[通用仓储能力](base-service-repository-guide.md)及[高级查询示例](../guide/base-service-advanced.md)。跨实体复用的操作在基类扩展，复杂联表、业务查询和针对性优化进入实体专属仓储。读写均须核对租户与软删除约束。

## 数据库与 SqlSugar 配置

**重要说明 - API 和 Auth 项目共享业务数据库**：
- **Radish.Api** 和 **Radish.Auth** 项目必须使用**相同的业务数据库配置**
- 核对两个宿主合并配置后的 `Databases`，确保 Main、Log、Chat 和其他启用的连接分别指向同一目标
- 这是因为 Auth 项目需要访问用户、角色、权限、租户等业务数据来验证身份和权限
- **OpenIddict 数据库**（`Radish.OpenIddict.db`）独立存储 OIDC 数据。Auth 提供认证服务，Api 使用同库的 OpenIddict Core 管理客户端，迁移由 DbMigrate 负责
- **本地业务 SQLite 文件统一存放在解决方案根目录的 `DataBases/` 文件夹**
- `DataBases/SystemConfigs/system-configs.json` 保存已注册系统设置的 Console 覆盖值，`system-config-change-logs.json` 保存变更审计历史；详细边界见 [系统设置治理专题](/guide/system-settings-governance) 与 [运行时配置边界与系统设置](/guide/runtime-configuration-boundaries)
- 面向人工审阅的本地 JSON 持久化文件应优先保持 UTF-8 可读文本落盘；中文默认直写，仅保留 JSON 语法必需或序列化器仍要求保留的转义
- `DataBases/` 目录下的运行时生成文件默认不纳入 Git；除仓库已显式放行的种子静态资源外，不得把本地状态文件作为源码资产提交

- `Program.cs` 需要在 `builder.Build()` 前调用 `builder.Services.AddSqlSugarSetup()`。该扩展定义于 `Radish.Extension.SqlSugarExtension`，内部依赖 `Radish.Infrastructure.Tenant.RepositorySetting`、`TenantUtil` 等组件，使用 `SqlSugarScope` 单例注入并绑定所有连接配置。
- `appsettings.json` 约定结构如下（**API 和 Auth 项目必须保持一致**）：

```json
{
  "MainDb": "Main",
  "Databases": [
    {
      "ConnId": "Main",
      "DbType": 2,
      "Enabled": true,
      "ConnectionString": "Radish.db"  // API 和 Auth 共享
    },
    {
      "ConnId": "Log",
      "DbType": 2,
      "Enabled": true,
      "ConnectionString": "Radish.Log.db",  // API 和 Auth 共享
      "HitRate": 50
    },
    {
      "ConnId": "Message",
      "DbType": 2,
      "Enabled": true,
      "ConnectionString": "Radish.Message.db",  // 通知专库（可选）
      "HitRate": 50
    },
    {
      "ConnId": "Chat",
      "DbType": 2,
      "Enabled": true,
      "ConnectionString": "Radish.Chat.db",  // 聊天专库
      "HitRate": 50
    }
  ]
}
```

  - `MainDb` 指定默认主库的 `ConnId`；`BaseDbConfig.MutiConnectionString` 会把该启用连接放在集合首位。
  - `DbMigrate doctor` 要求 `Databases` 至少启用 `Main`、`Log` 和 `Chat` 三条连接。启用连接只支持 `Sqlite (2)` / `PostgreSql (4)`，先整组校验 provider 再处理 SQLite 路径；`Slaves` 仅保留历史模型，当前未接入主从路由或自动切换。
- `Snowflake` 段存放雪花 ID 的 `WorkId` 与 `DataCenterId`，本地/测试/生产必须配置为互不相同的整数（0~30），避免多节点冲突；`appsettings.json` 只保存兜底值，本地差异请放到 `appsettings.Local.json`，部署差异请通过环境变量覆盖，以便按服务器或容器分配固定编号。
- Program 在调用 `builder.Services.AddSqlSugarSetup()` 后会立即读取 `Snowflake` 段并设置 `SnowFlakeSingle.WorkId/DatacenterId`，因此只要在环境配置中写好差异值即可，无需在扩展或仓储层重复配置；若服务器时间曾被回拨，务必同步调整新的 WorkId。
- `BaseRepository` 通过 `IUnitOfWorkManage` 获取 `SqlSugarScope` 单例，内部根据泛型实体的 `[Tenant(configId)]` 特性切换连接；未标注特性的实体沿用 `MainDb`，标注了 `configId="Log"` 等值（大小写不敏感）的实体会自动访问对应库。需要写入日志库或其他独立库的模型务必显式添加 `TenantAttribute`，以免错写入主库；若实体启用了 `[MultiTenant(TenantTypeEnum.DataBases)]`，`BaseRepository` 会通过 `TenantUtil.GetConnectionConfig()` 在运行期动态添加租户库配置。
- 业务 SQLite 的 `ConnectionString` 使用数据库文件名，由 `BaseDbConfig.SpecialDbString` 归入解决方案根目录的 `DataBases`；从 `AppContext.BaseDirectory` 向上未找到 `Radish.slnx` 时，使用 `Environment.CurrentDirectory` 作为根目录。PostgreSQL 保留配置连接串，本地敏感配置放入不提交的 `appsettings.Local.json`，部署通过环境变量覆盖。其他 provider 的历史明文连接文件读取分支已删除；分库租户及 OpenIddict / Hangfire 同样只允许 SQLite / PostgreSQL，详见[数据库连接管理](/guide/database-connection)。
- SQL AOP 通过 `SqlSugarAop.Executing / Executed / ConnectionChecked` 生成受控操作、参数数量及耗时摘要，不输出 SQL 正文、参数名 / 值、用户或表名。普通诊断需要 Development 宿主、Development 日志模式、Diagnostics 与 `SqlAopLog.Enabled` 同时开启；CRUD 与 SkipTables / SkipUsers 只筛选普通诊断，慢操作 / 连接独立启用。PostgreSQL 时间参数规范化不依赖日志开关，SqlSugar 缓存仍使用 `Radish.Common.CacheTool.SqlSugarCache`。
- 宿主使用 `RuntimeLoggingSession + AddSerilogSetup` 选择旧 / 候选链路。旧链路按 Serilog 配置分流应用与 SQL 日志，候选启用后仅生成规范 JSONL；默认候选开关关闭。介质、路径及背压边界见[日志系统](/guide/logging)，生成规则见[统一事件契约](/features/unified-logging-contract)。

### 多租户隔离模式示例

- **字段隔离（单表）**：`BusinessTable : ITenantEntity` 依赖 QueryFilter 自动按 `TenantId` 过滤；调用 `GET /api/v1/Tenant/BusinessTable` 可查看仅当前租户可见的数据，`.http` 示例位于 `Radish.Api.Tests/HttpTest/Radish.Api.Tenant.http`。
- **表隔离**：`MultiBusinessTable` 标注 `[MultiTenant(TenantTypeEnum.Tables)]`，`TenantUtil.SetTenantTable()` 会在运行期改写表名为 `表名_{TenantId}`，示例接口 `GET /api/v1/Tenant/MultiBusinessTable`。
- **分库隔离**：`SubLibBusinessTable` 标注 `[MultiTenant(TenantTypeEnum.DataBases)]`，`TenantUtil.GetConnectionConfig()` 根据租户配置动态注入连接，示例接口 `GET /api/v1/Tenant/SubLibBusinessTable`（参考 `.http` 文件）。租户主数据需在数据库中预配 `TenantConfigId/DbConnectionStr` 等字段，且 `App.HttpContextUser` 必须包含合法 `TenantId`。

### 多租户隔离策略矩阵（实体设计规范）

| 隔离方式 | 适用场景 | 优点 | 成本/限制 | Radish 当前建议 |
| --- | --- | --- | --- | --- |
| 字段隔离（`ITenantEntity`） | 大多数业务主数据与交易数据（用户、帖子、商品、订单、资产） | 改造成本最低，查询与聚合最灵活 | 需要严格依赖统一仓储过滤，防止手写 SQL 漏条件 | **默认方案**，新业务实体优先采用 |
| 表隔离（`[MultiTenant(Tables)]`） | 单实体数据量极大、冷热明显、跨租户联合查询极少（如超高频消息/流水） | 物理拆表降低单表压力，单租户巡检更快 | 需要处理跨表统计、DDL 维护与分表治理 | 达到性能阈值后再引入，不提前复杂化 |
| 分库隔离（`[MultiTenant(DataBases)]`） | 合规强隔离、超大租户独占资源、跨地域/专有化部署 | 隔离级别最高，容量与运维可独立扩展 | 运维成本最高，跨租户查询和迁移最复杂 | 仅对“战略大租户/合规场景”启用 |

### 当前实体映射（M12 租户补齐）

| 业务域 | 实体 | 当前隔离方式 | 备注 |
| --- | --- | --- | --- |
| 用户与社区 | `User`、`Post`、`Comment`、`Channel*`、`Notification*`、`Attachment` | 字段隔离（`ITenantEntity`） | 统一由 Repository 租户过滤接管 |
| 商城交易 | `Product`、`Order`、`UserBenefit`、`UserInventory` | 字段隔离（`ITenantEntity`） | 支持公共租户（`TenantId=0`）+ 私有租户数据 |
| 资产与经验 | `UserBalance`、`UserExperience`、`UserExpDailyStats`、`CoinTransaction`、`ExpTransaction` | 字段隔离（`ITenantEntity`） | 已纳入统一租户读写约束 |
| 日志与审计 | `BalanceChangeLog` | 字段隔离（`ITenantEntity`）+ `Log` 库 + 按月分表 | 属于“字段隔离 + 业务库拆分 + 时间分表”组合方案 |
| 多租户示例 | `MultiBusinessTable`、`SubLibBusinessTable` | 表隔离 / 分库隔离 | 用于验证两种高级隔离模式 |

### 字段隔离写入约束（仓储统一规则）

- 当 `App.HttpContextUser.TenantId > 0` 时，`BaseRepository` 在写入阶段会强制将实体 `TenantId` 归一为当前租户，避免跨租户写入。
- 当请求上下文无租户（`TenantId<=0`）时，默认仅允许写入公共租户（`TenantId=0`）。
- 在无租户上下文下，若要写入指定租户（`TenantId>0`），仅允许 `System/Admin` 角色或无 HTTP 上下文的后台系统任务执行；普通用户上下文会直接拒绝。
- 详细实施和审计记录见：[tenant-isolation.md](./tenant-isolation.md)。

## 跨语言扩展（Rust 原生库）

- 目的：为图片处理、文件哈希等 CPU 或 IO 密集任务提供 Rust 实现；统一扩展库位于 `Lib/radish.lib/`，并以 `[DllImport("radish_lib")]` 进行加载。生产 API 只承载真实业务能力，性能基准保留在 Rust 本地模块与测试入口，不通过 HTTP Controller 暴露。
- 构建流程：
  1. 安装 Rust 工具链（rustup + stable 均可）。
  2. 在仓库根目录执行：`cd Lib/radish.lib && cargo build --release`（或使用 `build.sh` / `build.ps1`）。
  3. 构建产物位于 `target/release/`：`radish_lib.dll`（Windows）、`libradish_lib.so`（Linux）、`libradish_lib.dylib`（macOS）。需要拷贝到 `Radish.Api/bin/<Configuration>/net10.0/` 或发布目录以便运行期自动加载（脚本已自动复制到 Debug 输出目录）。
  4. 在 `Lib/radish.lib/` 执行 `cargo test` 验证 `src/benchmark/` 等本地模块；若需新增 C# / Rust 对比，应建立独立测试或 benchmark 工程，不得重新暴露生产 HTTP 端点。
- 目录规划：Rust 扩展库已迁移到根目录 `Lib/radish.lib/`，与其他前端项目保持一致的目录结构，便于管理和维护。
- 提交规范：Rust `target/` 目录与生成的 `.dll/.so/.dylib` 依旧忽略；若需要在 CI 中编译 Rust，请在构建脚本中加入 `cargo build --release` 与共享库复制步骤。

## 枚举与魔术数字规范

- 用户、角色、部门、租户等业务对象的“状态”、“类型”、“级别”等字段，禁止在代码中直接使用 `-1`、`0`、`1` 之类的魔术数字。
- 必须为这类字段定义**语义明确的枚举或常量**，统一放在 `Radish.Shared.CustomEnum`（推荐，用于跨模块/跨前后端共享）或 `Radish.Model` 中，例如：`UserStatusCodeEnum.Normal/Unknown`、`UserSexEnum.Male/Female`、`DepartmentStatusCodeEnum.Normal`、`AuthorityScopeKindEnum.Self/All`。
- 实体类中应使用枚举类型或整型字段 + 枚举映射的方式，Controller 和 Service 逻辑一律基于枚举名/常量判断，避免出现 `if (status == 1)` 这类难以理解的比较。
- 枚举命名需体现业务语义，避免 `Status0/Status1` 这类无含义命名；建议按业务维度划分命名空间，例如统一集中在 `Radish.Shared.CustomEnum` 下管理用户状态、性别、部门状态、权限范围、HTTP 状态码等。
- 数据库存储可以使用 `int` 或 `smallint`，但必须在代码层用枚举封装，并在 Mapperly 或显式转换逻辑中保持枚举与整型之间的映射一致。
- 新增或修改状态码时，优先扩展枚举，而不是在各处散落新增数字常量；涉及前端时也应在前后端共享的枚举/常量文件中保持同步。

## 新增实体与字段的标准流程

> 业务库以实体定义、有序迁移和每库 `RadishSchemaVersion` 为准。OpenIddict 独立库分别维护 SQLite 与 PostgreSQL 的 EF migrations。两条链路统一由 `Radish.DbMigrate apply` 执行。详见[数据库结构变更协作口径](/guide/database-schema-change-governance)。

1. **设计与建模**
   - 在 `Radish.Model` 中定义/修改实体类型（继承 `RootEntityTKey<TKey>`），补充字段、注释与 `[SugarColumn]` 等特性。
   - 若涉及状态码、类型枚举等，优先在 `Radish.Shared.CustomEnum` 下新增或扩展枚举（如 `UserStatusCodeEnum`、`UserSexEnum`、`DepartmentStatusCodeEnum`、`AuthorityScopeKindEnum`、`HttpStatusCodeEnum`）。
   - 确认前后端对外暴露的是 ViewModel/DTO，而不是直接暴露实体。

2. **代码层变更（实体/枚举）**
   - 修改实体字段时同步更新：
     - 对应的 ViewModel/Vo（位于 `Radish.Model/ViewModels`）。
     - Mapperly 映射（位于 `Radish.Service/Mapping`）。
     - 相关 Service/Controller 中对该字段的使用（避免遗漏）。
   - 新增状态/类型字段时，禁止直接写 `-1/0/1`，必须通过 `Radish.Shared.CustomEnum` 中的枚举来表达语义。

3. **编写迁移与校验**
   - 把新表、字段、索引、约束和历史数据回填纳入有序迁移，保留已发布的 ID 与 checksum。种子仅维护幂等基础数据。
   - SQLite 与 PostgreSQL 均须覆盖迁移前置检查、执行与结果校验。

4. **隔离验证新库和已有库**
   - 分别核对[迁移工具与宿主配置](../guide/configuration.md#config-precedence)。DbMigrate 读取自身及仓库根目录 Local，不能通过 Api 的 Local 确定目标。
   - 先只读执行 `doctor` 并检查报告。已有数据先备份，已登记基线的库用 `apply` 前滚。`init` 仅用于空库建结构，不能替代升级或 OpenIddict 迁移。
   - 对照[初始化步骤](../guide/getting-started.md#local-database-init)，覆盖空库、旧基线升级、重复 `apply`、严格 `verify`、异常拒绝和备份恢复。

5. **测试与生产发布**
   - 已有测试库和生产库先备份。已有生产库通过[生产发布编排](../guide/production-database-migration-deployment.md)停写、备份、迁移和独立校验。应用回退须配套恢复数据库。
   - 首次空库按[部署场景](../deployment/guide.md#deployment-paths)处理，宿主启动时不得自动改表。

---

## BaseService 与 BaseRepository 使用约束

- 简单 CRUD 默认由 Controller 注入 `IBaseService<TEntity, TVo>`，不要为每个实体创建只转发基础方法的专属 Service。
- 只有在多实体事务、复杂业务验证、外部服务协作或专属查询确有需要时，才定义 `IService` 并实现自定义 Service；实现应继承 `BaseService<TEntity, TVo>` 复用基础能力。
- Repository 只返回实体，Service 对外必须映射为 DTO / Vo；Controller 禁止直接注入 `IBaseRepository<TEntity>`。
- Service 严禁直接访问 `_repository.Db.Queryable` 或 `_repository.DbBase.Queryable`；优先扩展或复用 Repository 查询能力。
- 去重、求和、最大值、最小值、平均值、批量查询和分页排序应在数据库侧完成，禁止先加载全量数据再做内存聚合，也要避免循环单条查询造成 N+1。
- 业务实体优先采用软删除；物理删除基础方法虽为兼容保留，但不得成为新业务的默认路径。
- 公共方法签名以当前接口与实现源码为准；完整能力清单、软删除字段、查询示例和自定义 Service 场景见 [BaseService 与 BaseRepository 专题指南](./base-service-repository-guide.md)。

## 实体与视图模型规范

### 软删除实体规范

- 需要软删除的业务实体必须实现 `IDeleteFilter`，包含 `IsDeleted`、`DeletedAt` 与 `DeletedBy`。
- 新记录默认 `IsDeleted = false`；软删除时记录时间与操作者，恢复时清理删除状态。
- 常规查询应依赖统一过滤能力排除已删除记录，不要在各业务查询中重复拼接口径不一的过滤条件。
- 业务删除优先调用 `SoftDeleteByIdAsync` / `SoftDeleteAsync`，需要恢复时调用对应 Restore 方法。
- 完整接口、实体示例与字段说明见 [BaseService 与 BaseRepository 专题指南](./base-service-repository-guide.md#软删除实体规范)。

### 视图模型规范

- 仓储层（Radish.Repository）只处理 `Radish.Model` 中定义的实体类型，禁止将实体对象直接向外暴露；Service 层获取实体后必须映射为视图模型再返回给 Controller。
- **ViewModel 命名规范**:
  - **类名**: 以 `Vo` 为后缀（如UserVo, ProductVo, OrderVo）
  - **字段名**: 所有字段必须添加 `Vo` 前缀
    - **UserVo特殊设计**: `Vo` 前缀 + 当前身份兼容字段并存；`VoDisplayName` / `VoDisplayHandle` 是公开展示主字段，`VoUserName` 仅表示历史 `UserName` 数据库列上的展示名兼容，不再表示登录名，禁止新增 `LoginName` / `UserRealName` 视图字段
    - **其他Vo模型**: `Vo`前缀 + 清晰字段名（如VoName, VoDescription, VoCreateTime, VoStatus）- 便于理解和维护
  - **前端适配**: 前端必须适配后端的Vo模型字段名，不得要求后端修改
  - **匿名对象禁用**: Controller方法严禁返回匿名对象，必须使用定义好的Vo类
  - **映射约定**：在 `Radish.Service/Mapping` 按业务域维护 Mapperly 映射；使用 `MapProperty` 明确声明 `Vo` 前缀和异名字段，使用 `MapperIgnoreTarget` 标明服务补全或写入保护字段。
  - 格式化、身份展示、权限归一化、撤回内容隐藏等语义保留为显式方法；禁止依赖属性同名推断敏感字段可以回写。
- Service 调用具体域映射方法，Controller / Repository 不承担实体与视图模型转换。
- DTO/Vo 定义集中在 `Radish.Model` 或 `Radish.Shared` 的对应目录下，提交前请自检实体与视图模型字段是否同步更新。

## 编译期映射与配置扩展

- `Radish.Service` 仅以 `PrivateAssets="all"` 引用 `Riok.Mapperly 4.3.1`（Apache-2.0）；生成器在编译期生成转换代码，宿主没有映射许可 key 配置。
- Mapper 默认检查所有目标字段（`RequiredMappingStrategy.Target`），严格构建阻断未处理目标字段；忽略项必须对应明确的保护、默认值或服务补全职责。集合保持顺序，null 集合转换为空集合；对象缺失返回 null。
- `BaseService<TEntity,TVo>` 接收明确的 `Func<TEntity,TVo>`；派生 Service 在构造函数传入域方法。`ServiceMappingRegistration.AddServiceMappings` 只为实际泛型服务实体对注册委托，API / Auth 宿主调用该入口。不得恢复通用 `Map<T>` 分派器或运行时扫描注册。
- 附件映射通过 scoped `IAttachmentUrlResolver` 生成原图与缩略图 URL，不使用静态服务定位器。普通纯映射方法不依赖 DI。
- 更新现有实体时使用专门的更新映射；ID、审计、上架状态、销量等保护项须有回归测试。修改映射时同步验证身份、租户、敏感字段、null / 集合和分页契约。
- `Radish.Common.AppSettingsTool` 为自定义配置入口，Program.cs 使用 `builder.Services.AddSingleton(new AppSettingsTool(builder.Configuration));` 注册后即可在任何层注入/静态调用。
  - 当需要分段读取配置时，统一调用 `AppSettingsTool.RadishApp(params string[] sections)`，禁止在业务代码中自行 new ConfigurationBuilder，以保证配置来源一致。
  - 强类型配置建议实现 `IConfigurableOptions`（位于 `Radish.Common.Option.Core`），由 `ConfigurableOptions` + `AllOptionRegister` 自动绑定，再通过 `IOptions<T>` 注入。
- `Radish.Common.Core.App` 负责缓存 `Configuration/WebHostEnvironment/RootServices`，Program.cs 必须依次执行 `hostingContext.Configuration.ConfigureApplication()`、`builder.ConfigureApplication()`、`app.ConfigureApplication()` 与 `app.UseApplicationSetup()` 才能完成注入；仅在无法通过构造函数注入时，才在静态上下文调用 `App.GetService<T>`、`App.GetOptions<T>`，并优先保证线程安全与生命周期一致。预启动阶段的非强制解析必须允许返回空，`App.CurrentUser` 必须回退匿名上下文；不得依赖其他测试或宿主先行初始化 `InternalApp.InternalServices`，强制解析才报告尚未 Build。
- 对应扩展支持 `Get<T>()`、`ObjToString()` 等常用方法，可在新增配置时同步补充注释，方便多人协作。

## 缓存策略

- `Radish.Extension.RedisExtension.CacheSetup` 提供统一的 `AddCacheSetup()`，需在 Program 的服务注册阶段调用；该方法会读取 `Redis.Enable`/`Redis.ConnectionString`/`Redis.InstanceName` 并自动在 StackExchange.Redis 与内存缓存之间切换。
- 若 `Redis.Enable=true`，启动时会构建单例 `IConnectionMultiplexer` 并注册 `IRedisBasketRepository`（包含 List/Queue 等常用 API），其他场景使用 `Radish.Common.CacheTool.ICaching` 进行增删查；禁用 Redis 时自动回落到 `IMemoryCache` + `IDistributedMemoryCache`。
- 所有新增缓存键应通过 `ICaching.AddCacheKey*` 记录，便于 `DelByPattern`/`Clear` 等工具批量清理；若需发布订阅或队列语义，请依赖 `IRedisBasketRepository`，不要在业务代码中自行 new 连接。
- 请勿将生产 Redis 连接串直接写入仓库，示例配置仅用于本地调试，线上需要通过环境变量或 Secret Manager 注入。

## AOP 与日志

- `ServiceAop` 与其注册已移除，不再逐方法捕获入参、响应或输出调用日志。Autofac 保留 `TranAop` 接口拦截，事务提交、回滚和保存点规则不因日志治理改变。
- 新运行日志优先注入 `ILogger<T>`；已有 Serilog 调用使用同一宿主日志管线继续迁移。使用登记的 `EventCode / SourceCategory` 和受控数值 / 枚举，禁止实体解构、自由文本载荷及异常正文进入普通运行日志。
- 已消费的异常由消费边界记录安全事件；继续传播的异常交给最终处理边界，事务 / 仓储层不重复记录 Error。重试、批次计数和降级的口径见[统一事件契约](/features/unified-logging-contract)。
- 业务审计、资金流水及治理记录保留原有事务与权限边界，不能用运行日志替代。生成端安全规则同时适用于旧与候选 sink，不依赖候选裁剪才满足约束。

## 项目依赖约定

- 前端依赖管理使用 npm 或 yarn，推荐使用 yarn 以提高安装速度和一致性
- 后端依赖管理使用 NuGet，推荐使用最新稳定版本的包（兼容 .NET 10）
- 所有第三方依赖需经过安全审查，确保无已知漏洞
- 定期更新依赖包，保持项目安全和性能
- 使用依赖锁定文件（如 package-lock.json 或 yarn.lock）确保团队成员使用相同版本的依赖
- 避免使用过时或不再维护的库，优先选择社区活跃且有良好文档支持的库
- 对于大型依赖，考虑使用按需加载或代码拆分以优化性能
- 记录所有依赖变更，确保团队成员了解更新内容和影响

## 示例实现与测试约定

- `Radish.Api/Controllers/UserController`、`Radish.Service/UserService`、`Radish.Repository/UserRepository` 与对应的接口项目组成“用户列表”示例。该示例演示分层调用方式和 DI 注册写法，亦为 Swagger/.http 文件中的演示请求提供数据。
- 示例仓储目前返回内存中的 Alice/Bob 两条静态数据，供开发联调、单元测试与文档说明复用；如需扩展，请保持“接口契约 + 数据映射 + 控制器”结构。
- `Radish.Api.Tests/Controllers/UserControllerTest` 使用 xUnit 校验示例接口返回 `OkObjectResult`，且至少包含两条用户数据；任何对示例链路的改动都必须同步更新该测试。
- `Radish.Api.Tests/HttpTest/Radish.Api.Tenant.http` 已加入“用户列表”调用示例，可在调试时直接复用；如新增演示接口，应当在 .http 文件中同步记录。

## SignalR 实时交互规范

- Hub 位置：所有实时交互入口放在 `Radish.Api/Hubs`（命名为 `*Hub.cs`），继承 `Hub<TClient>` 以启用强类型调用；公共消息 DTO 定义在 `Radish.Model` 中，避免前后端字段不一致。
- DI 与调用：业务服务通过注入 `IHubContext<T>` 或 `IHubContext<T, TClient>` 发送消息，禁止在 Controller 中直接 new Hub；需要跨层推送时在 Service 层聚合，保持仓储层不涉及实时推送。
- 客户端：`radish.client` 使用 `@microsoft/signalr`，连接封装在 `shared/signalr/useSignalrHub.ts`（预留）中，负责断线重连、心跳与 Token 附带；前端只暴露订阅型 API。
- 安全：Hub 仅接受已认证用户，连接时附带 JWT（Query 或 Header），后台在 `OnConnectedAsync` 验证租户/角色；Hub 方法命名遵循 PascalCase，禁止接受动态字符串并在方法内再次鉴权。
- 可扩展性：生产部署多实例时启用 Redis Backplane，并限制客户端分组订阅；压测期间通过 `MaximumReceiveMessageSize` 控制 payload，必要时启用 MessagePack 序列化。
- 调试：添加 `Radish.Api/Hubs/hubs.http` 或在现有 `.http` 文件中记录 `/negotiate` 请求；本地开发启用 `builder.Services.AddSignalR().AddJsonProtocol(...)` 并结合浏览器 Network 面板排查。

## 前后端通信安全要求

- 所有前后端数据交互必须通过 HTTPS 进行，禁止使用明文 HTTP，确保传输链路具备 TLS 加密。
- 前端不做自定义“二次加密”（不做 RSA 前端加密）；敏感字段依赖 TLS 传输加密，后端负责安全存储与校验（见 [密码安全](/guide/password-security)）。
- 若同时涉及本地缓存或离线存储，需确保不会以明文形式存储账号、密码、令牌等敏感信息。
- 开发联调阶段同样遵循 HTTPS 约束，建议始终从 Gateway 入口访问服务以贴近真实部署环境。

## 国际化（i18n）约定

- 支持语言固定为 `zh`（简体中文）与 `en`（英语），默认使用 `zh`，统一使用中性语言代码，所有多语言扩展（如 `zh-TW`、`en-GB`）在此基础上继续演进。
- 前端（radish.client）负责界面文案、交互提示等 UI 文本的多语言管理，统一使用 `react-i18next`：
  - 所有新页面禁止写死中文/英文字符串，必须通过 `t('app.title')`、`t('auth.login')` 等 key 访问文案。
  - i18n key 采用“小写 + 点号分隔”的层级命名：`{domain}[.{subDomain}].{meaning}`，推荐顶级域包括：`app.*`、`auth.*`、`user.*`、`weather.*`、`oidc.*`、`error.*`、`info.*`、`lang.*` 等。
  - 详细示例与最佳实践见 [国际化指南](/architecture/i18n) 的“前端国际化规范”。
- 后端（Radish.Api / Radish.Auth）负责错误/提示类系统消息的多语言资源管理：
  - `.resx` 资源文件统一命名为 `Errors.<culture>.resx`，使用中性语言代码后缀：
    - API：`Radish.Api/Resources/Errors.zh.resx`、`Errors.en.resx`
    - Auth：`Radish.Auth/Resources/Errors.zh.resx`、`Errors.en.resx`（可选 `Errors.resx` 作为默认）
    - 通过 `IStringLocalizer<Errors>` 访问。
  - 在各宿主 `Program.cs` 中使用 `RequestLocalizationOptions + UseRequestLocalization`，按 HTTP 头 `Accept-Language` 或 QueryString 选择当前 `CultureInfo`：
    - 支持文化固定为 `zh` 与 `en`，`DefaultRequestCulture = \"zh\"`。
    - API：优先使用 `Accept-Language` 头（插入 `AcceptLanguageHeaderRequestCultureProvider` 至首位）。
    - Auth：优先顺序为 Query String → Cookie → `Accept-Language`，方便登录页切换语言。
- API 响应统一使用 `MessageModel<T>`/`MessageModel` 三件套结构：
  - 对外字段固定为：`StatusCode` + `IsSuccess` + `MessageInfo` + `Code?` + `MessageKey?` + `ResponseData?`。
  - `Code`：业务错误码，面向日志与前端精细化判断，采用大驼峰命名（如 `Auth.InvalidCredentials`、`User.NotFound`）。
  - `MessageKey`：与 `.resx` 和前端 i18n 映射的 key，沿用 `error.*` / `info.*` 命名规范（如 `error.auth.invalid_credentials`）。
  - `MessageInfo`：按当前文化翻译后的完整提示句子，由后端本地化组件生成，作为前端兜底展示内容。
- 前端发起 HTTP 请求时必须携带 `Accept-Language` 头：
  - 统一通过 `@radish/http`、业务 API helper 或 `requestJson<T>()` 等封装写入 `Accept-Language: i18n.language || 'zh'`，避免在页面中分散设置。
  - 前端解析响应时优先使用 `messageKey` 做 i18n 映射，仅在 key 缺失或解析失败时回退到 `MessageInfo`。
- 所有新接口、新页面默认遵循上述统一模式：Controller 返回 `MessageModel<T>`，通过 `IStringLocalizer<Errors>` 提供多语言文案，前端使用 `requestJson<T>` + `parseApiResponse` 完成解析与提示。

## 前端桌面化 UI 规范

`/desktop` 保留历史窗口、Dock 和深链兼容。新增页面首先按正式 Web 的 PC 和 mobile 入口设计，接入[壳层策略](../frontend/shell-strategy.md)与[代表页流程](../frontend/pencil-representative-page-workflow.md)。兼容入口按影响面验证。

## radish.client 前端规范

> 技术栈、目录结构、状态管理、测试策略等完整说明见 [前端设计](/frontend/design)，以下列出与后端协作密切的约束。

1. 敏感字段的传输、存储和校验按上文通信安全要求及[密码传输评审](../guide/password-transport-and-request-signature.md)执行。
2. 组件统一使用函数式写法，结合 `useState`、`useMemo`、`useEffect` 等 Hook 管理状态与生命周期，避免继续编写 Class 组件。
3. 使用 `const` 定义组件与内部函数，遵循 React 不可变范式，常规情况下避免 `function` 声明以减少作用域、提升与 `this` 绑定问题。
4. 禁用 `var`，默认 `const`，仅在确需重新赋值时选用 `let`；在 React 顶层逻辑几乎无需 `let`，如需持久化可变值，优先用 `const + useState` 组合处理。
5. 编译器、依赖或构建链变更先按范围评审，提交前核对当前工作区配置和受影响应用。

## Radish.Api 接口规范

1. API 方法全部位于 Server 层 Controller 命名空间，统一使用 `[Route("api/[controller]/[action]")]` 作为路由前缀。
2. 需鉴权的 API 必须在 Controller 或 Action 上添加 `[Authorize(Permissions.Name)]`；无需鉴权的显式标注 `[AllowAnonymous]`，避免默认放行。
3. Controller Action 默认遵循 `[Produces("application/json")]` 与 RESTful 设计原则，除非业务场景要求其他内容类型或风格。
4. `UserController.GetUserById` 使用 `[HttpGet("{id:long}")]` 声明路径参数，访问 `/api/v1/User/GetUserById/1` 可验证模型绑定；对应 `ApiModule.LinkUrl` 必须使用 `/api/v1/User/GetUserById/\d+`，后续路由参数沿用显式约束与权限正则配套的写法。
5. 实体类存放在 Model 层 `Models` 命名空间并继承 `RootEntityTKey<TKey>`（含主键 Id）；若有自定义外键实体，同样继承该基类。视图模型位于 `ViewModels` 命名空间，按对外暴露字段设计，无继承硬性要求。
6. 实体与视图模型的映射集中在 `Radish.Service/Mapping`，按业务域定义 Mapperly 映射与显式转换，避免在 Controller 或仓储中手动映射。
7. 新增对外接口遵循以下流程：
   （1）在 Model 层定义实体与视图模型；
   （2）在 Extension 层配置映射关系；
   （3）在 Core 层实现算法或数据处理；
   （4）在 IService 层声明接口；
   （5）在 Service 层实现接口，注入 `IBaseRepository` 或专用仓储并完成映射；
   （6）（可选）若泛型仓储不满足需求，在 IRepository/Repository 层定义并实现专用仓储；
   （7）在 Server 层通过依赖注入调用 IService，完成数据返回或存储。
8. Server 层对外暴露的 Controller 禁止直接注入 `IBaseRepository` 或任何业务仓储，所有数据访问需经由 Service 层封装。
9. 角色-API 授权依赖 `ApiModule.LinkUrl` 进行正则匹配，因此 URL 必须以 `/` 开头；若 Action 路由包含路径参数（如 `[HttpGet("{id:long}")]`），请在 `LinkUrl` 中写入对应的正则版本（示例：`/api/User/GetById/\d+`），否则 `RadishAuthPolicy` 无法命中该路由。

## API 版本控制规范

### 版本控制策略

- Radish 采用 **URL 路径版本控制**方式，这是业界标准且最直观的版本管理方案（GitHub、Stripe、Twitter 等主流 API 均采用此方案）。
- 版本号格式为 `v{major}.{minor}`，在 URL 路径中以 `v{major}` 形式体现（如 `v1`、`v2`）。
- 所有 API 路由必须包含版本号：`/api/v{version}/{controller}/{action}`。
- 使用 `Asp.Versioning.Mvc` (8.1.0) 和 `Asp.Versioning.Mvc.ApiExplorer` 提供版本控制支持。

### Controller 版本声明

每个 Controller 必须明确声明其所属的 API 版本：

```csharp
[ApiController]
[ApiVersion(1)]  // 声明为 v1 版本
[Route("api/v{version:apiVersion}/[controller]/[action]")]
[Produces("application/json")]
[Tags("功能模块")]
public class MyController : ControllerBase
{
    // Actions...
}
```

**关键特性说明：**
- `[ApiVersion("1.0")]`: 声明 Controller 支持的版本，可同时声明多个版本
- `v{version:apiVersion}`: 路由模板中的版本占位符，运行时自动替换为实际版本号
- 版本号采用 Major.Minor 格式（如 1.0, 2.0）
- URL 中显示为 v1, v2（由 `GroupNameFormat = "'v'VVV"` 配置）

### 版本划分原则

**v1 (稳定版本)：**
- 核心业务接口：用户管理、认证授权等
- 已发布到生产环境的稳定 API
- 必须保持向后兼容，不得破坏性变更
- 示例：LoginController、UserController

**v2 及更高版本（预览/实验版本）：**
- 仍在演进的新功能接口
- 实验性功能或重大重构
- 可包含破坏性变更
- 当前没有生产 v2 Controller；只有在真实产品或迁移契约成立时才创建新版本，不以演示接口占位

### OpenAPI 文档配置

**自动文档生成：**
- 系统通过 `IApiVersionDescriptionProvider` 自动发现所有 API 版本
- 只为实际存在的 Controller 版本动态生成 OpenAPI 文档；当前为 `/openapi/v1.json`
- Scalar UI 自动展示版本选择下拉菜单，切换版本时文档内容自动过滤

**文档配置位置：**
- `Radish.Extension/OpenApiExtension/ScalarSetup.cs` 负责统一配置
- 每个版本的文档描述、示例、服务器列表均可独立定制
- 支持版本弃用标记（在 `Info.Description` 中添加警告）

**Scalar UI 版本切换：**
`ScalarSetup` 遍历 `IApiVersionDescriptionProvider.ApiVersionDescriptions` 注册文档，不维护固定的 v1 / v2 清单。新增真实版本后，OpenAPI 与 Scalar 会随 Controller 版本自动出现。

### XML 注释规范

所有 Controller 和 Action 必须提供完整的 XML 注释：


```csharp
/// <summary>
/// 功能简述
/// </summary>
/// <param name="paramName">参数说明</param>
/// <returns>返回值说明</returns>
/// <remarks>
/// 详细说明，包括：
/// - 业务逻辑
/// - 请求示例
/// - 响应示例
/// - 注意事项
/// </remarks>
/// <response code="200">成功响应说明</response>
/// <response code="401">未授权说明</response>
[HttpGet]
[ProducesResponseType(typeof(MessageModel<T>), StatusCodes.Status200OK)]
[ProducesResponseType(typeof(MessageModel), StatusCodes.Status401Unauthorized)]
public async Task<MessageModel<T>> MyAction(string paramName)
```


**关键要求：**
- 必须启用 XML 文档生成（在 `.csproj` 中配置 `<GenerateDocumentationFile>true</GenerateDocumentationFile>`）
- 使用 `[ProducesResponseType]` 明确声明所有可能的响应状态码
- 使用 `[Tags]` 对 API 进行分组（如"认证管理"、"用户管理"、"系统管理"）
- 为 v2+ 版本在注释中标注 "(v2)" 等版本标识

### 版本迁移指南

1. 新增版本时声明 `ApiVersion`，说明具体契约差异并更新 XML 注释。按真实 Controller 校验 API Explorer、OpenAPI 和 Scalar。
2. 共用 Controller 可以声明多个版本，特定 Action 通过 `MapToApiVersion` 绑定。
3. 弃用旧版本时声明 `Deprecated = true` 并核对文档警告，至少保留一个完整版本周期再移除。

### 版本控制配置（Program.cs）

`Radish.Api/Program.cs` 通过 `AddApiVersioning` 开启版本报告，默认版本 1，API Explorer 按 `'v'VVV` 分组并替换 URL 版本占位符。调用方应显式使用已声明的版本路径。

### URL 格式示例

**v1 接口：**
```
GET /api/v1/Post/GetList?pageIndex=1&pageSize=20
GET /api/v1/Leaderboard/GetLeaderboard?pageIndex=1&pageSize=50
```

当前没有生产 v2 接口，因此不维护空版本 URL 示例；新增 v2 时必须同时补齐产品边界、兼容策略与对应 OpenAPI 契约。

### 版本响应头

启用 `ReportApiVersions` 后，响应头会包含版本信息：

```
api-supported-versions: 1.0
api-deprecated-versions: (空或已弃用的版本)
```

### 文档访问

- **Scalar UI**: `https://localhost:5000/scalar`（本机直连：`http://localhost:5100/scalar`）
- **OpenAPI JSON**:
  - v1: `http://localhost:5100/openapi/v1.json`（或经 Gateway：`https://localhost:5000/openapi/v1.json`）

### 常见问题

**Q: 是否可以不指定版本？**
A: 不推荐。虽然系统会使用默认版本 (v1)，但显式指定版本更清晰。

**Q: 如何在权限表中配置版本化 URL？**
A: `ApiModule.LinkUrl` 中必须包含版本号的正则，例如：`/api/v1/User/GetUserList` 或 `/api/v\d+/User/GetUserList`。

**Q: 前端如何调用不同版本？**
A: 直接修改 URL 路径中的版本号即可，无需修改请求头或参数。

**Q: 是否支持查询参数或请求头版本控制？**
A: 系统支持但不推荐。URL 路径版本控制是最佳实践，工具支持最好，用户体验最佳。
