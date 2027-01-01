---
maintenance: living
---

# 配置管理指南

## 概述

Radish 项目只保留三种配置文件：共享 `appsettings.Shared.json`、宿主默认 `appsettings.json`、本地覆盖 `appsettings.Local.json`。敏感数据不进入 Git，部署差异统一通过环境变量覆盖。运营可调参数与 Console 系统设置的职责边界见 [运行时配置边界与系统设置](/guide/runtime-configuration-boundaries)。

## 配置文件结构

| 文件 | 维护范围 |
| --- | --- |
| 根目录 `appsettings.Shared.json` | 提交共享默认项，如日志级别、`Snowflake:DataCenterId`、`MainDb`、`Databases` 和 Redis 开关。 |
| 项目目录 `appsettings.json` | 提交宿主默认项，如路由、`Cors`、`Snowflake:WorkId` 和 `Redis:InstanceName`。 |
| `appsettings.Local.json` | 仅存本地差异，禁止提交。Api、Auth、Gateway 各自读取项目配置。DbMigrate 额外读取解决方案根目录的本地覆盖。 |

不新增 `appsettings.Development.json`、`appsettings.Production.json`、`appsettings.*.json.example` 等变体。部署凭据由受控环境注入，`Deploy/.env` 保持本机私有。

## 日志内网接收候选

`RadishLogging:Ingest` 默认为关闭。启用前需指定独立端口、明确公共 Kestrel endpoints、部署 / 服务允许列表及独立 collector 凭据；`Credential` 只放本地未提交配置或环境变量。接收模式继承 `RadishLogging:Mode`，不从载荷决定。完整键、预算、失败行为与运行授权边界见[接收入库方案](../features/unified-logging-l3-ingest-plan.md#7-当前配置与验证入口)。配置存在不代表当前任务获得服务启动授权。

<a id="native-discovery"></a>

## Native 实例发现

Auth 的 `NativeConnection:InstanceId` 默认为空，基础 Compose 不开启发现。启用时通过本地配置或环境变量 `NativeConnection__InstanceId` 指定公开的非零 UUID。`OpenIddict:Server:Issuer` 须为公开 HTTPS 根地址，与已配置的 `RADISH_PUBLIC_URL` 一致。修改或清空标识后重启所有 Auth 副本。[实例标识、备份恢复和响应契约](../frontend/client-server-connection-plan.md#discovery)

[Android](../frontend/client-server-connection-plan.md#android-auth-binding) 与 [macOS](../frontend/client-server-connection-plan.md#auth-binding) 登录要求目标站点启用原生发现，并使用客户端与系统浏览器均信任的 HTTPS。未开启发现的初始构建站点仅支持游客访问。已启用站点重启复验失败时停在恢复页。标准 OIDC 发现与 JWKS 独立于上述开关。

## 普通 Web 会话候选

`OpenIddict:WebSession:Enabled` 缺省为 `false`。基础 Compose 将同一 `RADISH_PUBLIC_URL` 作为 `OpenIddict__Server__Issuer` 注入 Auth 和 API，供客户端登记、Scalar 授权与令牌地址以及页面回调使用。基础模板保持普通 Web 会话关闭。[基础 Compose](https://github.com/RadishIntelligence/Radish/blob/dev/deploy/docker-compose.yaml) · [公开地址解析](https://github.com/RadishIntelligence/Radish/blob/dev/src/Radish.Common/HttpContextTool/OidcPublicEndpoints.cs)

隔离验收使用仓库的 Compose 覆盖文件，`PROBE_WEB_SESSION_ENABLED` 缺省为 `false`。候选启用时，Auth 经公开 HTTPS Gateway 回连令牌端点，用 `OpenIddict__WebSession__ClientSecret` 验证 `radish-web` 客户端身份。Web 密钥环存放在 `OpenIddict__WebSession__KeysPath` 指定的独立持久卷，保护证书的路径和密码分别由 `OpenIddict__WebSession__KeyCertificate__Path` 和 `OpenIddict__WebSession__KeyCertificate__Password` 提供。证书轮换时保留仍在使用的旧密钥文件，在 `OpenIddict:WebSession:PreviousKeyCertificates` 数组中配置旧证书的 `Path` 和 `Password`，使现存会话可读。认证库回档时，先在入口关闭期间撤销回档的普通 Web 会话、对应授权和有效 refresh token，再开放续期。[候选覆盖文件](https://github.com/RadishIntelligence/Radish/blob/dev/scripts/auth-session/compose.candidate.yaml) · [密钥轮换](../records/auth-session-key-rotation-2026-11-28.md) · [回档恢复](../records/auth-session-backup-restore-2026-11-28.md)

<a id="config-precedence"></a>

## 配置加载优先级

各宿主会清空默认配置源再加载。下表从低到高排列，同一键以后加载的值为准。`Shared` 表示 `appsettings.Shared.json`，`Local` 表示 `appsettings.Local.json`。

| 宿主 | 加载顺序 | 定位依据 |
| --- | --- | --- |
| Api | Shared → 宿主 `appsettings.json` → 宿主 Local → 环境变量 | `Radish.Api/Program.cs` 从 `AppContext.BaseDirectory` 读取宿主配置。检查构建输出中实际生效的文件。 |
| Auth、Gateway | Shared → 宿主 `appsettings.json` → 宿主 Local → 环境变量 | 两个宿主的 `Program.cs` 使用相对宿主路径。Auth 的 JSON 提供程序启用变更重载，Gateway 未启用。 |
| DbMigrate | Shared → `Radish.DbMigrate/appsettings.json` → 迁移项目 Local → 解决方案根目录 Local → 环境变量 | `Radish.DbMigrate/DbMigrateBootstrap.cs`。根目录 Local 会覆盖迁移项目的同名键，Api 与 Auth 不自动继承。 |

### 配置合并机制

- **单值按键覆盖。** `Redis__Enable=true` 对应 `Redis:Enable`，会覆盖 JSON 中该键。`__` 分隔层级。
- **对象按子键合并。** 仅覆盖 `Snowflake:WorkId` 时仍继承共享 `DataCenterId`。
- **数组按索引合并。** `Databases__0__ConnectionString` 改的是索引 `0`，不会按 `ConnId` 查找或清空其他项。切换 provider 时逐项核对连接标识、`DbType` 和连接串。仅覆盖 `Cors__AllowedOrigins__0` 也会保留后面的来源。

## 快速开始

### 新开发者配置步骤

本地默认使用 SQLite 与内存缓存，无需创建 Local 文件。首次运行先按[快速开始](./getting-started.md#local-database-init)核对目标库并执行 `apply`，开发默认账号另行选择。已就绪的库可按[运行手册](./operations-runbook.md)直接启动。

部署时由 `Deploy/docker-compose.yaml` 将 `Deploy/.env` 的变量映射到各容器。未被引用的变量不会自动成为宿主设置。生产必须固定与发布记录匹配的不可变 `v*-release` 镜像。[部署指南](../deployment/guide.md#deployment-paths)区分测试、生产首次空环境和已有生产库升级。

<a id="oidc-public-origin"></a>

### OIDC 公开地址与验签

- [Gateway 标准发现与 JWKS](./gateway.md#oidc-discovery)优先使用 `RADISH_PUBLIC_URL`。未设置时读取 `GatewayService:PublicUrl`，本机默认 `https://localhost:5000`。使用与 Auth 的 `OpenIddict:Server:Issuer` 一致的 HTTPS 根地址，保留非默认端口，不带凭据、路径前缀、查询或片段。外层 TLS 代理须传递公开主机、端口和 `https`。Gateway 与 Auth 各自读取配置，验收时核对实际 `issuer` 和 `jwks_uri`。
- 未设置 `RADISH_PUBLIC_URL` 时，`Radish.Api` 使用 `Authority=http://localhost:5200` 直接向 Auth 获取 OIDC 元数据。配置非空值后启用[部署态本地验签](./authentication.md#api-jwt-validation)。两条路径都不能证明 Gateway 发现入口可达。
- 测试部署与生产部署下，`Radish.Api` 需要额外读取与 `Radish.Auth` 共享的 signing 证书路径和密码：
  - `OpenIddict__Encryption__SigningCertificatePath`
  - `OpenIddict__Encryption__SigningCertificatePassword`
- Api 应以只读方式挂载与 Auth 同源的 signing `.pfx`，供本地 JWT 验签。

## 配置项说明

### 1. Snowflake ID 配置

`DataCenterId` 由共享配置维护，默认值为 `0`。Api 和 Auth 的 `appsettings.json` 约定同一部署内 `WorkId` 在 0–30 范围内分别分配。默认 Api 为 `0`，Auth 为 `2`，扩展副本时核对标识唯一性。

### 2. 数据库配置

先核对 `MainDb`、`Databases` 与 `OpenIddict:Database` 的共享默认值，再比对各宿主覆盖。默认 SQLite 文件位于解决方案根目录的 `DataBases/`。部署态采用 PostgreSQL。

| 用途 | 配置键 | 默认 SQLite 文件 |
| --- | --- | --- |
| SqlSugar 业务连接 | `Databases` 索引 `0 / 1 / 2 / 3` 依次为 `Main / Log / Message / Chat` | `Radish.db`、`Radish.Log.db`、`Radish.Message.db`、`Radish.Chat.db` |
| OIDC 客户端、授权码与令牌 | `OpenIddict:Database` | `Radish.OpenIddict.db` |
| 后台任务存储 | Api 的 `Hangfire` | `Radish.Hangfire.db` |

Api 与 Auth 共用业务库和 OpenIddict 存储。DbMigrate 迁移的目标须与应用一致。详见[数据库总览](/guide/database-overview)。

### 2.1 文件上传与存储配置

文件上传链路由三组配置共同约束：`FileStorage` 负责存储后端、大小与扩展名、图片处理、水印和去重；`UploadRateLimit` 负责用户级并发、频率与日容量预留；`ChunkedUpload` 负责分片大小、会话有效期和临时目录。

| 节点 | 职责 | 当前默认与硬约束 |
| --- | --- | --- |
| `FileStorage` | 存储后端、大小、扩展名、图片处理、水印、去重 | 当前只实现 `Local`；用户附件真值为 `attachmentId`，读取走 `/_assets/attachments/*` |
| `UploadRateLimit` | 单用户并发、分钟尝试次数、日容量预留 | 默认启用，`5` 个并发、`20` 次 / 分钟、`100 MiB` / 日 |
| `ChunkedUpload` | 分片大小、会话有效期、临时目录 | 默认启用，`1 / 2 / 10 MiB` 最小 / 默认 / 最大分片，`24h` 会话，`DataBases/Temp/Chunks` |

- `BusinessType` 白名单是 `Radish.Shared/Constants/AttachmentBusinessTypes.cs` 的代码契约，不允许通过配置扩展；新增类型必须同步授权策略与测试。
- `FileStorage:Local:BaseUrl=/uploads` 只用于版本内置 `DefaultIco` 兼容路径；如需修改，必须同步 Gateway 和外层反向代理的可信精确路由，且不得暴露整个用户上传根目录。
- `ChunkedUpload:Enable=true` 时必须满足 `0 < MinChunkSize <= DefaultChunkSize <= MaxChunkSize <= 10 MiB`、会话有效期 `1-168h`、临时目录非空；相对目录按解决方案根解析。
- 完整默认值、业务类型、限流结算、分片会话和部署停止线统一查看[文件上传与附件管理](/features/file-upload-design)，本页不重复维护大段配置副本。

### 2.2 Hangfire 定时任务配置

`Radish.Api/appsettings.json` 中的 `Hangfire:DbType` 与 `Hangfire:ConnectionString` 指定任务存储。SQLite 支持文件名或 `Data Source=...`，PostgreSQL 使用独立连接串。

`Dashboard:RoutePrefix` 指定面板路径。`FileCleanup` 下的 `DeletedFiles`、`TempFiles`、`RecycleBin` 与 `OrphanAttachments` 分别配置 Cron 表达式 `Schedule` 和以天或小时计的保留周期。面板访问限制与调度示例见[Hangfire 定时任务](/guide/hangfire-scheduled-jobs)。

### 2.3 OpenIddict 存储配置

OpenIddict 使用 EF Core。`Radish.DbMigrate apply` 执行 schema 迁移，`Radish.Auth` 维护官方客户端等种子，`Radish.Api` 复用同一库提供客户端管理 API。新配置使用 `OpenIddict:Database:DbType` 与 `OpenIddict:Database:ConnectionString`，`ConnectionStrings:OpenIddict` 仅用于兼容。见[OpenIddict 数据库与迁移](/guide/authentication-openiddict-database)。

### 2.4 数据库 provider 示例

- SQLite 默认值为 `DbType=2`，按[数据库连接管理](/guide/database-connection)核对文件路径。
- PostgreSQL 使用 `DbType=4`。完整六库映射见 `Deploy/docker-compose.yaml`。SqlSugar 连接使用 `Databases__0__DbType` 至 `Databases__3__DbType` 及同索引的 `ConnectionString`。OpenIddict 与 Hangfire 单独设置各自的 `DbType` 和连接串。

启用的 `Databases` 连接、分库租户以及 `OpenIddict:Database` / `Hangfire` 配置都执行相同的 provider 支持校验。其他已知类型或未知整数在连接前明确失败；业务配置整组校验通过后才处理 SQLite 路径。错误提示只包含配置位置、provider 和支持类型，不回显连接串。`Enabled=false` 的历史业务条目不加载，重新启用时仍须满足支持范围；枚举数值保持不变，不自动转换存量配置或租户数据。SQL Server / MySQL / Oracle 的历史 `dbCountPsw1_*Conn.txt` 读取路径已移除。

正式依赖为 `SqlSugarCoreNoDrive 5.1.4.207`，Common 显式提供 Npgsql / Microsoft.Data.Sqlite `10.0.0` 并固定 SystemCommon `8.5.0`；SQL Server / SNI 仍为传递资产，不表示支持 SQL Server 配置。采用与验证边界见[NoDrive 正式收缩方案](../features/nodrive-adoption-plan.md)。

### 3. Redis 配置

本地默认 `Redis:Enable=false`，使用内存缓存。`Redis:Enable` 与 `Redis:ConnectionString` 使用共享默认值，`Redis:InstanceName` 在宿主中配置。测试与生产 Compose 注入 `Redis__Enable=true` 和 `Redis__ConnectionString`，连接所需口令从 `RADISH_REDIS_PASSWORD` 取得。

连接串可设置 `password`、`ssl`、`allowAdmin`、`abortConnect` 与以毫秒计的 `connectTimeout`。分别核对认证、传输加密、管理命令权限、首次连接失败行为和超时，避免将实际口令写入示例或日志。

### 3.1 Time 时间配置（2026-02 新增）

共享配置 `appsettings.Shared.json` 中的 `Time` 配置段用于统一 API、DbMigrate 等宿主的系统业务时区与前端展示格式：

```json
{
  "Time": {
    "DefaultTimeZoneId": "Asia/Shanghai",
    "DisplayFormat": "yyyy-MM-dd HH:mm:ss"
  }
}
```

字段说明：
- `DefaultTimeZoneId`：系统默认时区，建议使用 IANA 时区 ID（如 `Asia/Shanghai`）。
- `DisplayFormat`：默认展示格式（前端按该约定渲染）。

相关接口：
- `GET /api/v1/User/GetTimeSettings`：公开接口，返回系统默认时区与展示格式。
- `GET /api/v1/User/GetMyTimePreference`：登录用户读取个人时区偏好。
- `POST /api/v1/User/UpdateMyTimePreference`：登录用户更新个人时区偏好（支持 IANA/Windows 时区 ID，后端会做规范化）。

实现约束：
- 数据库存储统一使用 UTC；PostgreSQL 写入前由独立的 SqlSugar 参数规范化契约处理 `DateTime` / `DateTimeOffset`，日志开关和测试执行顺序不得改变该行为。
- 前端按“用户偏好时区 > 浏览器时区 > 系统默认时区”回退策略进行展示。
- 绝对时刻、业务自然日、物理 `date` 列与测试时钟的完整规则见 [时间语义与业务自然日](/guide/time-semantics)。

### 3.2 Seed 与首次管理员初始化

`Seed:DeveloperDefaultsEnabled` 是部署安全相关开关：

```json
{
  "RadishDeployment": {
    "Stage": "production"
  },
  "Seed": {
    "DeveloperDefaultsEnabled": false
  }
}
```

规则：

- 默认值为 `false`，此时 `Radish.DbMigrate apply / seed` 只创建角色、权限、Console 授权、论坛 / 商城 / 等级等系统基础数据，不创建 `system / admin / test` 开发账号、默认密码、默认头像或用户角色绑定。
- `RadishDeployment:Stage` 用于区分种子安全边界，当前允许值为 `local / test / production`；未配置或未知阶段不允许创建开发默认账号。
- 当 `Seed:DeveloperDefaultsEnabled=true` 时，`DbMigrate` 只允许在 `RadishDeployment:Stage=local/test` 下继续执行；若阶段为 `production`、未配置或未知值，会直接失败退出，避免生产误开固定账号。
- 本地直接运行 `Radish.DbMigrate` 时，可在仓库根目录或 `Radish.DbMigrate/` 下创建未提交的 `appsettings.Local.json`，设置 `RadishDeployment:Stage=local` 与 `Seed:DeveloperDefaultsEnabled=true` 后再执行 `apply`。
- `DbMigrate` 控制台输出的 `Environment` 是 .NET 宿主环境名；未显式设置 `DOTNET_ENVIRONMENT` 时可能显示 `Production`，但开发默认账号是否允许创建以 `RadishDeployment:Stage` 与 `Seed:DeveloperDefaultsEnabled` 为准。
- 本地容器验证使用 `Deploy/docker-compose.local.yaml`，显式设置 `RadishDeployment__Stage=local` 与 `Seed__DeveloperDefaultsEnabled=true`，保留开发演示账号的开箱体验。
- 受控测试环境如确需固定开发账号，可在 `.env` 中显式设置 `RADISH_DEPLOYMENT_STAGE=test` 与 `RADISH_SEED_DEVELOPER_DEFAULTS_ENABLED=true`；普通测试部署建议继续保持关闭，并通过首个管理员初始化或环境负责人创建测试账号。
- 生产部署必须设置或保持 `RADISH_DEPLOYMENT_STAGE=production` 与 `RADISH_SEED_DEVELOPER_DEFAULTS_ENABLED=false`；生产环境严禁开启开发默认用户种子。
- Auth 登录页不再展示任何内置测试账号提示；即使本地或受控测试环境显式创建了开发演示账号，也应通过文档或人工约定获得账号信息。
- OpenIddict 官方客户端种子不受该开关影响；`radish-client / radish-console / radish-scalar` 与 `radish-api scope` 仍由 `Radish.Auth` 启动时维护，并跟随 `RADISH_PUBLIC_URL` / Issuer 更新回调地址。

新测试 / 生产环境首次部署后，当系统检测到还没有 `System / Admin` 管理员时，前端会进入首个管理员初始化页。当前代码由 `BrowserAppRouter` 在顶层统一挂载 `BootstrapGate`，覆盖公开路由、Workbench、登录态私域、WebOS 历史 Root 和 OIDC 回调；各业务入口不再重复包裹门禁。只有 bootstrap 状态为 `ready` 时才挂载实际页面和 OIDC 回调，避免初始化未完成时提前进入认证或业务路由。初始化页要求部署人员输入展示名、邮箱和强密码，后端会做服务端校验和并发保护；已有管理员后，初始化接口不可再创建账号。

### 4. 编译期映射

实体映射使用 `Riok.Mapperly 4.3.1` 与 `Radish.Service/Mapping` 中的显式转换，不需要运行时许可配置。旧 `AutoMapper:LicenseKey` / `AutoMapper__LicenseKey` 已无读取入口，可从本地和部署 Secret 配置中删除；无需为 Mapperly 新建配置文件。映射规范见[开发规范](../architecture/specifications.md)。

### 5. CORS 配置

Api、Auth 与 Gateway 通过 `Radish.Common/CoreTool/CorsOriginResolver.cs` 解析来源。可解析的 `RADISH_PUBLIC_URL` 提供主来源，否则回退到宿主 `Cors:AllowedOrigins`。两种情况下都会合入 `Cors:AdditionalAllowedOrigins`，仅保留有效 HTTP(S) 来源并去重。部署时核对最终列表和实际预检响应，避免用单索引覆盖代替完整校验。

### 6. Gateway 配置（仅 Radish.Gateway 项目）

`GatewayService:PublicUrl` 用于公开地址。`DownstreamServices` 配置健康目标，`ReverseProxy:Clusters` 指定转发目的地。改地址时分别核对两者。路由、会话、端口、`FrontendService:BaseUrl` 和 TLS 终止位置见[Gateway 服务网关](./gateway.md)。

## 配置示例

| 需要做的事 | 查看示例与验证方法 |
| --- | --- |
| 创建本地开发账号或初始化新库 | [本地配置与初始化](./getting-started.md) |
| 切换业务库和认证库 | [业务连接](/guide/database-connection)与[OpenIddict 存储](/guide/authentication-openiddict-database)，逐项核对上表中的数据库 |
| 部署 PostgreSQL、Redis 和反代 | [部署变量和执行入口](../deployment/guide.md#deployment-paths)及[已有库升级流程](/guide/production-database-migration-deployment) |
| 调试来源、路由或 OIDC 回调 | [Gateway 排障](./operations-runbook.md#gateway-troubleshooting)和[公开地址与验签](#oidc-public-origin) |

## 兼容性说明

现有 `AppSettingsTool.RadishApp("Snowflake", "WorkId")` 和 `IOptions<T>` 继续使用注册的配置。排查时按[宿主实际加载顺序](#config-precedence)核对最终值。

## 安全最佳实践

本地凭据放在未提交的 Local 文件或环境变量中。CI 使用受控的 Secret 注入，部署依据 Compose 映射逐项注入。不要在共享模板、命令记录、调试输出或工单中粘贴凭据、完整连接串或展开的 `.env`。

## 常见问题

**配置修改为何没有生效？** 先检查实际运行的宿主、配置文件路径与构建输出，再检查环境变量和数组剩余项。分支切换会保留被忽略的 Local 文件。需要重启时，重启对应宿主后再核对目标行为，数据库问题按[本地运行与排障](./operations-runbook.md#local-db-troubleshooting)定位。

**如果误提交了敏感数据怎么办？**

立即吊销并轮换泄露的密码或密钥，再由仓库管理员按团队流程清理 Git 历史、协调受影响分支和远端镜像。历史重写属于破坏性操作，不应直接照抄通用命令执行。

## 相关文档

- [ASP.NET Core 配置系统](https://learn.microsoft.com/zh-cn/aspnet/core/fundamentals/configuration/)
- [开发规范](/architecture/specifications)
- [部署指南](/deployment/guide)
