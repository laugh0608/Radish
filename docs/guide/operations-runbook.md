---
maintenance: living
---

# 本地运行与排障手册

本手册适用于已完成[本地开发库初始化](./getting-started.md#local-database-init)的环境。首次使用空库先完成 `apply`，组合启动只负责启动服务。

## 1. 选择启动模式

### 一键组合启动

适合第一次跑通全链路或需要快速确认多宿主联动：

```bash
pwsh ./start.ps1
./start.sh
```

`start.sh` 的组合启动会记录后台服务进程组和子进程树。按下 `Ctrl+C` 或收到 `SIGTERM` 时，脚本会先对后台服务发送 `TERM` 并短暂等待；若仍有子进程残留，再发送 `KILL` 清理，避免 `Radish.Auth`、`Radish.Gateway` 或前端 dev server 留在后台占用端口。

### 单服务启动

按需在独立终端运行各服务。

```bash
dotnet run --project Radish.Api
dotnet run --project Radish.Gateway --launch-profile https
dotnet run --project Radish.Auth

npm run dev --workspace=radish.client
npm run dev --workspace=radish.console
```

## 2. 最小验证顺序

如果你只是想先确认当前分支是不是健康的，建议从这里开始：

```bash
dotnet build Radish.slnx -c Debug
npm run validate:baseline:quick
```

如果你改动了共享前端包，再补：

```bash
npm run type-check --workspace=@radish/ui
npm run type-check --workspace=@radish/http
```

完整验证口径见 [验证基线](/guide/validation-baseline)。

## 3. 常用观测入口

- Web 首页 `https://localhost:5000/`，普通浏览器默认进入 `/discover`
- Gateway 服务门户 `https://localhost:5000/server`
- 文档应用 `https://localhost:5000/docs`
- Web 功能地图：`https://localhost:5000/workbench`
- WebOS 历史入口：`https://localhost:5000/desktop`
- Gateway 健康检查：
  - `https://localhost:5000/health`
  - `https://localhost:5000/healthz`
- Scalar：`https://localhost:5000/scalar`
- Client：`http://localhost:3000/`
- Console：`http://localhost:3100/`

## 4. 手工接口回归入口

- 目录：`Radish.Api.Tests/HttpTest`
- 使用说明：`Radish.Api.Tests/HttpTest/README.md`
- 模块索引见 [API 说明索引](/guide/api-index)

如果本轮改动触达身份语义、Claim、Auth 协议输出或 Token 解析，优先再补：

- [身份语义防回归手册](/guide/identity-claim-regression-playbook)
- `npm run validate:identity`

## 5. 日志与本地文件

- 应用日志：`Logs/{ProjectName}/Log.txt`
- SQL 日志：`Logs/{ProjectName}/AopSql/AopSql.txt`
- 上传目录默认配置：`DataBases/Uploads`
- 分片临时目录默认配置：`DataBases/Temp/Chunks`

以上文件路径属于默认旧日志链。L3-A 内网接收候选独立受 `RadishLogging:Ingest:Enabled` 控制，默认关闭；Gateway 和普通 API 端口访问 `/internal` 返回 404 是隔离行为。启用条件、专用端口 / 凭据、失败状态与迁移入口见[接收入库方案第 7 节](../features/unified-logging-l3-ingest-plan.md#7-当前配置与验证入口)，本地测试不等于真实监听或 collector 已接入。

停写排空时可用同一 API 镜像显式执行 `dotnet Radish.Api.dll --runtime-log-ingest-only`，保持内网凭据校验与 Log 写入。先停止业务入口及包含 Hangfire 的普通 API，再启动维护接收器。健康排空或保全 503 待投递缓冲后，停 collector 和维护接收器，再备份 Log、JSONL 和缓冲。[隔离顺序及部署待核项](../features/unified-logging-l3-ingest-plan.md#l1-l3-compose-preflight)

如果你怀疑是配置或运行态问题，优先先看：

1. 当前宿主是否读取到了正确的 `appsettings.Local.json`
2. 当前对外入口是否仍与 `RADISH_PUBLIC_URL` / `Issuer` 一致
3. 当前 CORS、端口与前端访问地址是否匹配

## 6. 常见排障路径

<a id="gateway-troubleshooting"></a>

### Gateway 监听、转发与健康检查

在本地服务已启动且信任开发证书的环境中，先区分监听、后端健康、代理路由与浏览器限制。

1. **确认入口。** 本地启动使用 `--launch-profile https`。Windows 使用 `netstat -ano | findstr :5000`，Linux / macOS 使用 `lsof -i :5000` 检查监听者，同时核对重定向辅助端口 `5001`。多实例时按实际端口检查。
2. **比较健康状态。** `/health` 默认只探测 Api 与 Auth。`/healthz` 还探测 Console，未启动 Console 时可能只有扩展检查显示 `Degraded`。
3. **定位 502。** 对照下方直连与代理响应，直连失败先检查对应宿主和数据库初始化。直连成功再比对 `DownstreamServices` 的探活地址、`ReverseProxy:Clusters` 的实际转发地址及网络连通性。容器内部使用服务名，不能照抄宿主机的 `localhost`。
4. **核对业务请求。** 匿名分类接口应返回 API 响应。若得到前端 HTML，检查是否命中根路径兜底。接口定义以[API 索引](./api-index.md)为准。

```bash
curl -i https://localhost:5000/health
curl -i https://localhost:5000/healthz
curl -i http://localhost:5100/health
curl -i http://localhost:5200/health
curl -i https://localhost:5000/api/v1/Category/GetTopCategories
```

**CORS 预检。** 把 `Origin` 换成浏览器实际来源，核对响应允许的来源、方法、请求头和凭据设置。预检成功后仍需核对实际 GET。

```bash
curl -i -X OPTIONS https://localhost:5000/api/v1/Category/GetTopCategories \
  -H "Origin: http://localhost:3000" \
  -H "Access-Control-Request-Method: GET" \
  -H "Access-Control-Request-Headers: Authorization"
```

**Console 与实时连接。** Console 下游应收到完整 `/console/**`，与 Vite 的 `base: '/console/'` 一致。检查 `RequestHeaderOriginalHost` 和外层代理的 WebSocket 升级头。实时连接另看协商路径、认证状态和重连结果。

- 启用[普通 Web 同源会话](../features/auth-session-overnight-recovery-plan.md#普通-web-前端与实时连接)且已登录时，使用 `/hub/web/{notification,chat,comment}` 和 `radish-web` bearer。令牌过期后应重新获取令牌并重连。
- 旧客户端使用 `/hub/{notification,chat,comment}`，游客评论使用 `/hub/comment`。路由和 Cookie 转发范围见[Gateway 服务网关](./gateway.md)。

### 前端启动后访问不了 API

优先排查：

1. Gateway / Api / Auth 是否都已启动
2. `VITE_API_BASE_URL` 或运行时配置是否仍指向正确入口
3. Gateway 转发和 CORS 是否与当前访问地址一致

### Gateway 可以访问，但原生客户端无法登录

- 需要自动发现协议端点时，按[标准发现与 JWKS](./authentication.md#oidc-gateway-check)核对公开源、签发方和签名公钥。两个精确路径仅接受 GET，使用 HEAD 检查会得到 405。
- Android 和 macOS 在打开浏览器前访问 `/connect/radish-instance`。返回 404 时先核对 [Auth 的实例 UUID](./configuration.md#native-discovery)。检查当前站点的地址、UUID 与 issuer。已启用站点复验失败会停在恢复页。
- [Android 本机联调](./gateway.md#android-模拟器访问-gateway)还要核对实际监听、设备转发及 Flutter 与浏览器各自的证书信任。浏览器能打开站点时，仍需核对客户端发现结果。

<a id="local-oidc-certificate"></a>

### 本机 Auth 健康检查通过，但 OIDC 发现或授权返回 500

若 OpenIddict 提示没有有效的 X.509 签名或加密证书，先检查 Auth 实际加载的 PFX。`/health` 只检查存活，`/healthz` 的证书项只检查能否加载。提交 `962a29dc` 使用的开发证书已于 2026-12-10 到期，2027-01-01 已[轮换开发证书](./authentication.md#local-auth-certificate)。Gateway 的 HTTPS 证书另行核对。

1. 执行 `npm run validate:identity` 检查仓库默认开发证书。如果测试通过但本机仍报错，检查 Auth 的 `appsettings.Local.json`、进程环境变量及容器挂载，确认签名和加密实际使用的文件及有效期。
2. 使用本机自备证书时，通过 `OpenIddict__Encryption__*` 配置签名和加密文件及密码。设置了 `RADISH_PUBLIC_URL` 的 API 同步使用该签名证书验签。不要把自备私钥或密码写入仓库。
3. 重启 Auth 和 API，用新会话经 Gateway 核对发现文档、JWKS、登录回调、令牌兑换和受保护接口。

**2027-01-01 登录复验。** 在隔离 SQLite 站点保留默认 Auth 证书配置，API 通过本地 Authority `http://localhost:5200` 获取元数据。5000 端口被占用，联验入口改为 `https://localhost:15443`，同步调整公开地址与签发方。浏览器仅对该隔离站点使用 Gateway 开发证书的公钥指纹，未修改系统信任。Gateway 发现文档中的授权、令牌及 JWKS 地址均指向该入口，JWKS 签名公钥与新证书一致。

无头 Chromium 桌面 `1920×1080`、移动 `390×844 @ DPR 3` 分用两个种子账号，从 `/circle?tab=following` 登录。两端均经 `/oidc/callback` 完成一次令牌兑换并回到原分区。首次进入和刷新后，关注列表、关系摘要均返回成功，通知 Hub 完成握手。未使用部署密钥或生产账号，未启动 Compose。

### 登录成功后跳转异常

优先排查：

1. 核对 Auth 与 API 的 `OpenIddict:Server:Issuer` 是否同为浏览器可访问的 Gateway 基址。Scalar 应从页面点击 **Authorize**，核对回调、令牌兑换及受保护账号读取。
2. 核对 Gateway 对 `/Account/*`、`/connect/*` 和普通 Web 的 `/web/session/*` 转发，并比对当前客户端登记的回调。
3. 核对跳转前后的 HTTPS、`X-Forwarded-Host` 与 `X-Forwarded-Proto`，以及浏览器记录的 Cookie 拒绝原因。Auth 的 `SameSite=None` 登录 Cookie 已配置 `SecurePolicy.Always`，使用 HTTPS 入口复核。
4. 排查登录表单被拒时，若 `AccountController` 的 Debug 事件已启用，可在 Auth 控制台或应用日志中用同一追踪标识关联拒绝原因和 MVC 重定向事件。目标 URL 与嵌套 `ReturnUrl` 已从事件中移除。[页面与日志复验](../records/auth-session-client-isolation-2026-11-28.md#scalar-gateway-retest)

### 前端共享包改完没生效

优先排查：

1. 根目录是否执行过 `npm install`
2. 当前是否从正确 workspace 启动了开发服务器
3. 是否需要重启当前 Vite 进程

<a id="local-db-troubleshooting"></a>

### 数据库行为与预期不一致

1. 核对[配置覆盖顺序](./configuration.md#config-precedence)、工作目录、构建输出和环境变量。根目录 Local 会被 DbMigrate 读取，Api 与 Auth 各自读取宿主配置。先在这些配置来源中核对最终生效的库名或文件，切勿公开完整连接串。
2. 从仓库根目录运行 `dotnet run --project Radish.DbMigrate -- doctor`。检查 provider、Warning 与 Error。输出会隐藏库名或文件，默认退出码也不能证明没有 Error。目标不明或存在错误时停止写入。
3. 本地新库或缺少 OpenIddict schema 时按[本地初始化](./getting-started.md#local-database-init)执行 `apply`。需要单独严格检查时执行 `dotnet run --project Radish.DbMigrate -- verify`。已有生产库走[生产升级流程](./production-database-migration-deployment.md)。

### SQLite 本地并发读写异常

本地 SQLite 场景下，`BaseRepository` 会按“连接配置 + 连接串”串行化执行同一 SQLite 文件上的通用仓储操作，覆盖插入、更新、删除 / 软删除、恢复、列表查询、分页查询、数量查询、存在性检查、联查、分表查询、去重和聚合等基础入口。这个策略用于降低默认 SQLite + Hangfire 后台任务或本地测试并发读写时出现 `database is locked`、`reader is closed / FieldCount when reader is closed` 以及连接生命周期异常的概率；它不改变 PostgreSQL 等外部数据库的异步查询路径，也不应被视为生产高并发数据库方案。

若仍在本地 SQLite 中观察到类似异常，优先确认：

1. 相关读写是否经过 `BaseRepository` 通用入口，或子类仓储自定义 SQLSugar 操作是否复用了 `ExecuteDbOperationAsync`。
2. 是否仍存在 Service 层绕过仓储直接访问 `Db.Queryable` / `ISqlSugarClient`。
3. 是否有 Hangfire 后台任务、前台请求或测试用例同时高频读写同一 SQLite 文件。
4. 是否已执行最新 `DbMigrate apply`，并重启相关宿主确认连接初始化已重新生效。
5. 若异常来自持续写入、多实例竞争或接近生产流量的压测，应优先切换 PostgreSQL，而不是继续扩大 SQLite 兜底。

## 7. 接手某个问题时的阅读顺序

1. [快速开始](/guide/getting-started)
2. [架构总览](/architecture/overview)
3. [开发规范](/architecture/specifications)
4. [API 说明索引](/guide/api-index)
5. [数据库总览](/guide/database-overview)
6. [当前进行中](/planning/current)

## 相关文档

- [快速开始](/guide/getting-started)
- [API 说明索引](/guide/api-index)
- [数据库总览](/guide/database-overview)
- [验证基线](/guide/validation-baseline)
