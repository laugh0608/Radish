---
maintenance: living
---

# Gateway 服务网关

## 概述

`Radish.Gateway` 是统一入口。这里维护路由、公开地址、代理头和健康检查契约。首次接手先读[本地初始化](./getting-started.md#local-database-init)，故障定位见[运行手册](./operations-runbook.md#gateway-troubleshooting)，发布按[部署场景](../deployment/guide.md#deployment-paths)选择流程。

### 核心职责

- ASP.NET Core 10 与 YARP 将前端、控制台、API、认证和实时请求分发到各下游。
- Razor Pages 在 `/server` 提供服务门户。`/` 进入正式 Web，普通浏览器默认打开 `/discover`。
- HealthChecks 聚合下游状态，Serilog 记录启动摘要及受控事件。

## 架构设计

### 服务拓扑

```text
本地开发    浏览器 → Gateway (HTTPS :5000)
测试或生产  浏览器 → 外层 HTTPS 代理 → Gateway (HTTP :5000)
                                      ├─ Api / Auth
                                      └─ Client / Console
```

### 端口配置

| 场景 | Gateway 公开入口 | Gateway 监听 | 说明 |
|------|------------------|--------------|------|
| **开发运行** | `https://localhost:5000` | `https://localhost:5000`，可选 `http://localhost:5001` 重定向 | 启动脚本或 `--launch-profile https` |
| **测试部署** | 测试域名的 HTTPS 入口 | `http://+:5000` | 与生产同构，TLS 由外部 `Nginx / Traefik / Caddy` 终止 |
| **生产部署** | `https://radish.example.com` | `http://+:5000` | TLS 由外部 `Nginx / Traefik / Caddy` 终止，Gateway 容器内仅 HTTP |

补充约束：
- `Radish.Api` 与 `Radish.Auth` 在部署态默认保持内部 HTTP，由 Gateway / 反向代理统一对外暴露。
- `radish.client` 与 `radish.console` 在部署态统一通过 Gateway 对外访问，不再要求前端单独暴露独立公网端口。
- `RADISH_PUBLIC_URL` 是部署态公开入口的单一真相源，Gateway、前端运行时配置和 OIDC Issuer 都应围绕它对齐。

## 项目结构

以下路径均相对于 `Radish.Gateway/`。

| 文件 | 职责 |
| --- | --- |
| `Program.cs` | 配置加载、中间件顺序、YARP、健康检查与 Razor Pages |
| `appsettings.json` | 下游地址、默认路由、变换和集群 |
| `WebSessionProxy.cs` | 补充同源会话及 Hub 路由，过滤会话与登录关联 Cookie |
| `OidcMetadataPolicy.cs` | 标准发现与 JWKS 的请求校验 |
| `HealthChecks/GatewayHostHealthChecks.cs` | 健康目标、分组和故障等级 |
| `Pages/Index.cshtml`、`wwwroot/js/index.js` | 服务门户和页面探测 |

## 配置说明

### 核心配置项

- `GatewayService:PublicUrl` 指定公开地址。`FrontendService:BaseUrl` 关联前端入口，公开 head snapshot 见[公开内容 SEO 与分享基线](/frontend/public-seo-sharing)。
- `DownstreamServices` 的 `BaseUrl` 和 `HealthCheckPath` 决定 API 与 Auth 探活位置。`ReverseProxy:Clusters` 决定实际转发地址。两组地址需要分别核对。
- `Cors` 和本地覆盖按[配置管理](./configuration.md#config-precedence)加载。部署使用 `Deploy/docker-compose.yaml` 映射环境变量。

### YARP 路由配置

Gateway 使用 YARP 进行路由转发，配置在 `appsettings.json` 的 `ReverseProxy` 节点。

#### 路由规则

| 路径模式 | 目标服务 | 说明 | 特殊配置 |
|---------|---------|------|---------|
| `/api/**` | Radish.Api (:5100) | 业务 API 接口 | [API 索引](./api-index.md) |
| `/sitemap.xml`、`/sitemaps/**` | Radish.Api (:5100) | 公开站点地图 | `Order: -100` |
| `/_assets/attachments/**` | Radish.Api (:5100) | 附件受控读取 | - |
| `/uploads/DefaultIco/**` | Radish.Api (:5100) | 版本内置可信默认图标 | - |
| `/scalar/**` | Radish.Api (:5100) | Scalar API 文档 | - |
| `/openapi/**` | Radish.Api (:5100) | OpenAPI 规范 | - |
| `/hangfire/**` | Radish.Api (:5100) | Hangfire 定时任务面板 | - |
| `/console/**` | radish.console (:3100) | 管理控制台 | 保留 `/console` 前缀，WebSocket |
| `/Account/**` | Radish.Auth (:5200) | OIDC 登录页面 | X-Forwarded-* 头 |
| `/connect/**` | Radish.Auth (:5200) | OIDC 协议端点及[原生实例发现](../frontend/client-server-connection-plan.md#discovery) | X-Forwarded-* 头，发现响应只使用部署配置 |
| `GET /.well-known/openid-configuration` | Radish.Auth (:5200) | 标准 OIDC 发现文档 | 精确匹配，校验公开源 |
| `GET /.well-known/jwks` | Radish.Auth (:5200) | OpenIddict 签名公钥集 | 精确匹配，校验公开源 |
| `/web/session/**` | Radish.Auth (:5200) | 普通 Web 同源会话 | X-Forwarded-* 头，由代码声明并复用 authCluster |
| `/hub/web/**` | Radish.Api (:5100) | 普通 Web 认证 Hub | WebSocket，由代码声明并复用 apiCluster |
| `/hub/notification`、`/hub/chat`、`/hub/comment` | Radish.Api (:5100) | 既有实时连接、游客评论 | WebSocket，保留旧客户端入口 |
| `/**` | radish.client (:3000) | 前端应用（最低优先级） | WebSocket, Order: 1000 |

<a id="oidc-discovery"></a>

#### 原生实例发现与 OIDC 发现文档

[默认配置](https://github.com/RadishIntelligence/Radish/blob/dev/src/Radish.Gateway/appsettings.json)中，`GET /connect/radish-instance` 与授权、换码、退出共用 `auth-connect-route`。Auth 未配置[实例 UUID](./configuration.md#native-discovery)时，原生发现返回 404。

标准发现供需要自动读取协议端点或签名公钥的客户端使用。`auth-oidc-discovery` 和 `auth-oidc-jwks` 以原路径转发到 `authCluster`，由 OpenIddict 生成响应。Gateway 不拼装或缓存文档。其他 `/.well-known/` 路径（包括 `oauth-authorization-server`）保留原有路由。

[入口校验](https://github.com/RadishIntelligence/Radish/blob/dev/src/Radish.Gateway/OidcMetadataPolicy.cs)在处理转发头和现有 HTTPS 重定向后执行，仅限制上述两条路径。

- 非 GET 返回 405 和 `Allow: GET`。路径大小写或尾斜杠不符时返回 404。
- [公开地址配置](./configuration.md#oidc-public-origin)无效时返回 503。还原后的协议、主机、端口或根路径与配置不符时返回 400。
- 通过校验后，YARP 按公开地址重建转发头，不复制传入的 Cookie、Authorization 或转发头链。外层代理仍须覆盖客户端传入的主机和协议转发头。

[内存回归](https://github.com/RadishIntelligence/Radish/blob/dev/tests/Radish.Api.Tests/Security/OidcMetadataGatewayTests.cs)覆盖 YARP 和 OpenIddict。[本机 HTTPS 双实例验收](../records/gateway-oidc-https-2026-12-17.md)已核对本站签发方、签名公钥和单站故障隔离。部署时按[发现与公钥验收步骤](./authentication.md#oidc-gateway-check)核对实际公开入口。

#### 附件路由

- 附件业务受控读取口径已经切换到 `/_assets/attachments/{id}` 与 `/_assets/attachments/{id}/thumbnail`。
- `Radish.Gateway/appsettings.json` 当前已内建 `/_assets/attachments/** -> Radish.Api` 路由，避免该路径落到前端兜底路由。
- 如果系统前面还有 `Nginx / Traefik / Caddy`，仍需确保该路径被继续放行到 Gateway，而不是被前端静态站点或默认首页吞掉。
- Gateway 与 API 均不得代理或静态暴露整个 `/uploads/**` 用户存储根目录；只保留 `/uploads/DefaultIco/**` 可信内置资产。业务附件必须经过 `/_assets/attachments/**` 的状态与访问权限判定。
- `/_assets/attachments/**` 是受控附件路由：Gateway 只负责转发，API 统一检查启用 / 删除状态和业务域授权。普通私有附件允许上传者或 `System / Admin` 读取；Chat 附件默认私有并按频道 / 消息访问权判定，管理员角色不自动穿透私聊；Wiki 附件默认私有并按当前正文、草稿、Revision 和实时文档 ACL 判定，`System / Admin` 角色本身不构成穿透权限。临时 token 使用独立的 `DownloadByToken` 入口，但消费前仍复用当前附件访问判定。`/uploads/DefaultIco/**` 只从 `${FileStorage:Local:BasePath}/DefaultIco`（默认 `DataBases/Uploads/DefaultIco`）提供版本内置图标。

#### 配置真相源

普通 Web 会话 Cookie 只随 `/web/session/**` 发往 Auth。短效登录关联 Cookie 仅随 `/Account/Login`、`/connect/authorize` 和 `/web/session/callback` 发往 Auth。其他上游不接收这两类 Cookie。[同源会话方案](../features/auth-session-overnight-recovery-plan.md#web-session-repair)

- 查找路由时同时核对 `appsettings.json`、`WebSessionProxy.cs` 和部署环境覆盖。`Program.cs` 中的 `/internal` 拦截先于转发执行，日志接收端口不通过公开 Gateway 暴露。
- 正式 Web 的 `/docs` 由 Client 提供，固定文档由 API 按配置同步。`/desktop` 保留历史兼容。接口文档走 `/scalar` 和 `/openapi/v1.json`。

#### 路由特性说明

**1. Console 路由保留 base 前缀**

Console 路由不移除 `/console` 前缀，转发路径与浏览器请求保持一致：

```
客户端请求: https://localhost:5000/console/dashboard
    ↓
Gateway 转发: http://localhost:3100/console/dashboard
```

这与 Console 的 Vite `base: '/console/'` 配置一致；重新引入 `PathRemovePrefix` 会破坏页面与静态资源路径。

**2. Auth 路由的代理头**

Auth 路由通过 `X-Forwarded-*` 传递请求上下文。标准发现和公钥路由使用 YARP 的 `X-Forwarded: Set`，以校验后的公开源生成链接。

- `X-Forwarded-Host` 传递公开主机和非默认端口
- `X-Forwarded-Proto` 传递公开协议
- `X-Forwarded-For` 传递代理解析出的来源地址

**3. WebSocket 支持**

Console 和 Frontend 路由启用 `RequestHeaderOriginalHost`，支持 Vite HMR 的 WebSocket 连接。

**WebSocket 配置说明**：
- Vite 开发服务器使用 WebSocket 进行热模块替换（HMR）
- `RequestHeaderOriginalHost` 转换确保 WebSocket 握手时 Host 头正确
- SignalR 实时通信也依赖 WebSocket 连接
- 生产环境需要确保反向代理支持 WebSocket 协议升级

**4. 路由优先级**

Frontend 根路由设置 `Order: 1000`（最低优先级），确保其他具体路由优先匹配。

### 部署环境口径

本地 `https` 启动配置同时监听 `5000` 与 `5001`，后者用于重定向。测试与生产由外层 Nginx、Traefik 或 Caddy 终止 TLS，Gateway 仅监听内部 HTTP。`RADISH_PUBLIC_URL` 必须与真实外部 HTTPS 入口一致。

#### 关键环境变量

| 变量 | 测试部署 | 生产部署 | 说明 |
|------|----------|----------|------|
| `RADISH_PUBLIC_URL` | 必填 | 必填 | 系统公开入口，Gateway / Frontend / OIDC 统一围绕它对齐 |
| `GatewayService__PublicUrl` | 由 Compose 从 `RADISH_PUBLIC_URL` 注入 | 由 Compose 从 `RADISH_PUBLIC_URL` 注入 | Gateway 门户显示与公开入口基准 |
| `GatewayRuntime__EnableHttpsRedirection` | `false` | `false` | 测试与生产都由外部反代终止 TLS，Gateway 容器内只监听 HTTP |
| `DownstreamServices__*` / `FrontendService__BaseUrl` / `ReverseProxy__Clusters__*` | 按需覆盖 | 按需覆盖 | 内部服务地址变更时再覆盖，默认 Compose 已给出最小值 |

如果你要看完整部署组合、证书持久化策略与 Nginx 示例，直接参考 [部署与容器指南](/deployment/guide)；如果你要看 Auth OIDC 证书策略，参考 [认证与授权指南](/guide/authentication)。

## 核心功能

### 1. 反向代理路由

核对请求路径、方法和 `Order` 后，再看目标集群与请求头变换。只有下游以根路径承载且契约明确要求时才使用 `PathRemovePrefix`。Console 必须保留 `/console` 前缀。

### 2. 健康检查

| 入口 | 覆盖范围 | 结果解读 |
| --- | --- | --- |
| `/health` | 带 `minimal` 标签的 `api-service` 与 `auth-service` | 纯文本状态。默认任一目标故障记为 `Unhealthy`。 |
| `/healthz` | 上述两项加 `console-service` | JSON 包括状态、生成时间、总耗时和 `entries` 明细。Console 目标取自 `consoleCluster` 的地址加 `/healthz`，单独失败记为 `Degraded`，不影响最小检查。 |

这些检查覆盖已配置的下游探活目标。业务 API、OIDC、WebSocket 和前端页面分别验证。

### 3. CORS 配置

`GatewayCorsPolicy` 对指定来源允许所有方法、请求头和凭据。主来源与补充来源的合并见[配置管理](./configuration.md)。启动摘要只记录来源数量，具体来源须核对配置和预检响应。

### 4. 日志记录

Gateway 通过共享 `AddSerilogSetup` 记录日志；以下文件路径适用于默认旧链，候选入口默认关闭；两条链均使用受控启动摘要，输出与级别见[日志系统](./logging.md)。

**日志输出**：
- **控制台**：彩色格式化输出，包含启动信息
- **文件**：`Logs/Radish.Gateway/Log.txt`（按天滚动）

**日志内容**：
- `runtime.startup_summary`：受控环境、监听端点 / CORS 来源 / 健康目标数量与已选择的 HTTPS 重定向、delegation 状态；不输出地址、Issuer 或证书信息
- HTTP / YARP 请求、转发、配置与条件性亲和 / 健康事件；当前未注册 `UseSerilogRequestLogging`
- 已治理精确来源输出固定事件与受控 failureKind，省略原始 URL、异常正文及 scope；范围见[统一日志契约第 59–64 节](../features/unified-logging-contract.md)

**启动摘要字段示例**（结构说明，不代表实际运行证据）：

```text
EventCode=runtime.startup_summary
startupHost=gateway
startupEnvironment=development
listenEndpointCount=2
corsOriginCount=4
healthTargetCount=3
startupHttpsRedirection=enabled
startupDelegation=removed
```

摘要由 `ApplicationStarted` 通知触发，只反映已选择状态与数量，不代替健康探测。`runtime.stopped` 在 `ApplicationStopped` 通知时、logger 释放前记录；不保证后续宿主释放完成。准确字段、输出保护和时机见[事件契约第 70、72 节](../features/unified-logging-contract.md)。

## 开发指南

### 本地启动

按[运行手册](./operations-runbook.md)启动各宿主。单独运行 Gateway 时从仓库根目录执行 `dotnet run --project Radish.Gateway --launch-profile https`。手工排查时可以直连本机下游，比对直连和代理结果。

### 访问地址

开发入口为 `https://localhost:5000`。`/server` 提供门户，`/health` 与 `/healthz` 提供探活，`/scalar` 和 `/openapi/v1.json` 提供 API 定义。匿名业务读取可用 `GET /api/v1/Category/GetTopCategories`。其他页面地址见[快速开始](./getting-started.md)。

### Android 模拟器访问 Gateway

Flutter Android 开发态也应通过 Gateway 统一访问后端，默认入口保持为 `https://localhost:5000`，不要改成 API 直连 `http://localhost:5100`。

Android 模拟器里的 `localhost` 默认指向模拟器自身。为了让模拟器访问宿主机 Gateway，同时保持本地开发 HTTPS 证书的 `localhost` 主机名一致，启动 Flutter Android 应用前需要执行 ADB 反向端口映射：

```powershell
adb reverse tcp:5000 tcp:5000
```

如果 `adb` 不在 `PATH` 中，使用本机 Android SDK 下的 `platform-tools/adb`（Windows 使用 `adb.exe`）。

不建议把 Android 模拟器入口改成 `https://10.0.2.2:5000`。该地址虽然能指向宿主机，但请求主机名会变成 `10.0.2.2`，与 Gateway 本地开发证书默认的 `localhost` 主机名不一致，容易在 TLS 握手阶段出现 `HandshakeException` 或 `Connection terminated during handshake`。

`adb reverse` 只提供端口转发。多台设备并用时按设备序列号和实际端口分别核对映射。登录前另查 [Auth 的实例配置](./configuration.md#native-discovery)、Gateway 监听和证书链。[双 AVD 实测](../records/f4-flutter-native-android-dual-instance-2026-12-17.md)中，Chrome 接受用户 CA 后原包仍无法验证站点。保留转发而关闭 Gateway 时也曾出现证书提示，排查时先确认服务可达。

### 添加新路由

先确认下游路径、鉴权与请求头边界。默认路由写在 `ReverseProxy:Routes`，按 `ClusterId` 复用或定义 `ReverseProxy:Clusters`，并核对各部署环境的地址覆盖。会话路由另查 `WebSessionProxy.cs`。重启 Gateway 后分别检查目标请求、错误方法、未授权请求以及前端兜底是否仍符合约定。

### 调试技巧

按[Gateway 排障步骤](./operations-runbook.md#gateway-troubleshooting)检查路由、CORS 和健康状态。临时日志级别覆盖放在未提交的 `appsettings.Local.json`。调整级别不会还原已省略的 URI、请求头或异常正文。生产日志策略不输出 Debug / Trace。

## 部署指南

### Docker 与 Compose

`Radish.Gateway/Dockerfile` 安装 OpenSSL，并通过 `Scripts/docker/gateway-entrypoint.sh` 启动。仅本地容器验证需要按需构建 Gateway 并使用开发 TLS 证书。测试与生产使用 GHCR 预构建镜像。

生产必须固定与发布记录匹配的 `v*-release` 镜像。首次空环境可按[部署指南](../deployment/guide.md#deployment-paths)启动 Compose。已有生产库升级按[生产发布编排](./production-database-migration-deployment.md)执行。

### 生产环境注意事项

- 外层代理传递正确的公开主机、协议与 WebSocket 升级头。内部 Gateway 不额外暴露 `5001`，Auth 保持内部可达。
- 核对 OIDC 证书持久化、CORS、公开域名、健康目标和应用重启策略。日志接收与生产切换边界见[统一日志专题](../features/unified-logging-governance-design.md)。
- 评估多副本时分别验证负载均衡、故障转移和延迟。API 分片上传的单实例约束见[文件上传与附件管理](/features/file-upload-design)。

## 常见问题

| 现象 | 排查入口 |
| --- | --- |
| 监听失败、502、Console 资源或 Hub 连接异常 | [运行手册](./operations-runbook.md#gateway-troubleshooting) |
| OIDC 回调或 Cookie 异常 | [登录排障](./operations-runbook.md#登录成功后跳转异常) |
| 发现文档或公钥地址异常 | [标准发现与 JWKS](#oidc-discovery) |
| Android 模拟器能开页面但无法登录 | [设备端口与客户端信任](#android-模拟器访问-gateway) |
| 日志级别或文件位置不符 | [日志系统](./logging.md) |

<a id="q7-signalr-websocket-连接失败"></a>

### SignalR WebSocket 连接失败

先区分普通 Web 同源会话、旧客户端与游客评论的 Hub 路径，再看协商请求、令牌到期和代理升级。具体步骤见[运行手册](./operations-runbook.md#gateway-troubleshooting)。

## 参考资料

- [YARP 官方文档](https://microsoft.github.io/reverse-proxy/)
- [ASP.NET Core 健康检查](https://learn.microsoft.com/en-us/aspnet/core/host-and-deploy/health-checks)
- [Serilog 文档](https://serilog.net/)
- [Radish 认证指南](./authentication.md)
- [Radish 配置指南](./configuration.md)
- [Radish 部署指南](/deployment/guide)
