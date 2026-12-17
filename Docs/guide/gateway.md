# Gateway 服务网关

## 概述

Radish.Gateway 是 Radish 项目的统一服务入口,负责提供服务门户页面、路由转发、健康检查聚合等功能。Gateway 采用 ASP.NET Core + YARP 反向代理实现,与 Radish.Api、Radish.Auth 等服务协同工作,为用户提供统一的访问入口。

### 核心职责

1. **服务门户**:提供欢迎页面,展示服务状态、文档说明、API 可视化工具
2. **路由转发**:通过 YARP 反向代理,将请求路由到后端服务(API、Auth、Console 等)
3. **健康检查**:聚合各服务的健康状态,提供统一的监控入口
4. **统一入口**:为前端、控制台与 API 文档提供统一的访问地址

### 技术栈

- **ASP.NET Core 10**:Web 框架
- **YARP (Yet Another Reverse Proxy)**:反向代理和路由转发
- **Razor Pages**:服务门户页面渲染
- **Serilog**:结构化日志
- **HealthChecks**:健康检查

## 架构设计

### 服务拓扑

```text
开发运行：
客户端 (浏览器/前端应用)
    ↓
Radish.Gateway (https://localhost:5000，可选 http://localhost:5001 -> 5000)

测试部署：
客户端 (浏览器/前端应用)
    ↓
Nginx / Traefik / Caddy (测试域名 HTTPS)
    ↓
Radish.Gateway (http://gateway:5000，容器内仅提供 HTTP)

生产部署：
客户端 (浏览器/前端应用)
    ↓
Nginx / Traefik / Caddy (https://radish.example.com)
    ↓
Radish.Gateway (http://gateway:5000，容器内仅提供 HTTP)

统一路由：
    ├─→ /api/** (业务 API → Radish.Api :5100)
    ├─→ /_assets/attachments/** (附件受控读取 → Radish.Api :5100)
    ├─→ /uploads/DefaultIco/** (版本内置可信默认图标 → Radish.Api :5100)
    ├─→ /scalar/** (API 文档 → Radish.Api :5100)
    ├─→ /openapi/** (OpenAPI 规范 → Radish.Api :5100)
    ├─→ /hangfire/** (定时任务面板 → Radish.Api :5100)
    ├─→ /console/** (管理控制台 → radish.console)
    ├─→ /Account/** (登录页面 → Radish.Auth :5200)
    ├─→ /connect/** (OIDC 端点 → Radish.Auth :5200)
    ├─→ GET /.well-known/openid-configuration (发现文档 → Radish.Auth :5200)
    ├─→ GET /.well-known/jwks (签名公钥 → Radish.Auth :5200)
    └─→ /** (前端应用 → radish.client，最低优先级)
```

### 端口配置

| 场景 | Gateway 公开入口 | Gateway 监听 | 说明 |
|------|------------------|--------------|------|
| **开发运行** | `https://localhost:5000` | `https://localhost:5000`，可选 `http://localhost:5001` 重定向 | IDE / `dotnet run` 默认口径 |
| **测试部署** | 测试域名的 HTTPS 入口 | `http://+:5000` | 与生产同构，TLS 由外部 `Nginx / Traefik / Caddy` 终止 |
| **生产部署** | `https://radish.example.com` | `http://+:5000` | TLS 由外部 `Nginx / Traefik / Caddy` 终止，Gateway 容器内仅 HTTP |

补充约束：
- `Radish.Api` 与 `Radish.Auth` 在部署态默认保持内部 HTTP，由 Gateway / 反向代理统一对外暴露。
- `radish.client` 与 `radish.console` 在部署态统一通过 Gateway 对外访问，不再要求前端单独暴露独立公网端口。
- `RADISH_PUBLIC_URL` 是部署态公开入口的单一真相源，Gateway、前端运行时配置和 OIDC Issuer 都应围绕它对齐。

## 项目结构

```
Radish.Gateway/
├── Pages/                      # Razor Pages 页面
│   ├── Index.cshtml           # 服务门户首页
│   └── _ViewImports.cshtml    # 视图导入配置
├── wwwroot/                   # 静态资源
│   ├── css/                   # 样式文件
│   │   └── site.css
│   └── js/                    # JavaScript 文件
│       └── health-check.js    # 健康检查脚本
├── appsettings.json           # 基础配置（包含 YARP 路由）
├── Program.cs                 # 应用入口
├── README.md                  # 部署说明
└── Radish.Gateway.csproj      # 项目文件
```

**注意**：Gateway 项目不需要 `appsettings.Local.json`，因为不包含数据库密码、API 密钥等敏感信息。开发运行直接使用默认配置；测试部署与生产部署优先通过 `Deploy/` 下的 `env-file + compose override` 覆盖配置。

## 配置说明

### 核心配置项

Gateway 的配置分为以下几个部分：

1. **CORS 配置** - 允许的前端域名
2. **GatewayService** - Gateway 公开访问地址
3. **DownstreamServices** - 下游服务地址（API、Auth）
4. **FrontendService** - 前端服务地址；公开 head snapshot 细节见 [公开内容 SEO 与分享基线](/frontend/public-seo-sharing)
5. **ReverseProxy** - YARP 路由和集群配置

### 基础配置 (appsettings.json)

```json
{
  "Cors": {
    "AllowedOrigins": [
      "http://localhost:3000",
      "https://localhost:3000",
      "http://localhost:3100",
      "https://localhost:3100"
    ]
  },

  "GatewayService": {
    "PublicUrl": "https://localhost:5000"
  },

  "DownstreamServices": {
    "ApiService": {
      "BaseUrl": "http://localhost:5100",
      "HealthCheckPath": "/health"
    },
    "AuthService": {
      "BaseUrl": "http://localhost:5200",
      "HealthCheckPath": "/health"
    }
  },

  "FrontendService": {
    "BaseUrl": "http://localhost:3000"
  }
}
```

### YARP 路由配置

Gateway 使用 YARP 进行路由转发，配置在 `appsettings.json` 的 `ReverseProxy` 节点。

#### 路由规则

| 路径模式 | 目标服务 | 说明 | 特殊配置 |
|---------|---------|------|---------|
| `/api/**` | Radish.Api (:5100) | 业务 API 接口 | - |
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

[默认配置](../../Radish.Gateway/appsettings.json)中，`GET /connect/radish-instance` 与授权、换码、退出共用 `auth-connect-route`。Auth 未配置[实例 UUID](./configuration.md#native-discovery)时，原生发现返回 404。

标准发现供需要自动读取协议端点或签名公钥的客户端使用。`auth-oidc-discovery` 和 `auth-oidc-jwks` 以原路径转发到 `authCluster`，由 OpenIddict 生成响应。Gateway 不拼装或缓存文档。其他 `/.well-known/` 路径（包括 `oauth-authorization-server`）保留原有路由。

[入口校验](../../Radish.Gateway/OidcMetadataPolicy.cs)在处理转发头和现有 HTTPS 重定向后执行，仅限制上述两条路径。

- 非 GET 返回 405 和 `Allow: GET`。路径大小写或尾斜杠不符时返回 404。
- [公开地址配置](./configuration.md#oidc-public-origin)无效时返回 503。还原后的协议、主机、端口或根路径与配置不符时返回 400。
- 通过校验后，YARP 按公开地址重建转发头，不复制传入的 Cookie、Authorization 或转发头链。外层代理仍须覆盖客户端传入的主机和协议转发头。

[内存回归](../../Radish.Api.Tests/Security/OidcMetadataGatewayTests.cs)覆盖 YARP 和 OpenIddict。[本机 HTTPS 双实例验收](../records/gateway-oidc-https-2026-12-17.md)已核对本站签发方、签名公钥和单站故障隔离。部署时按[发现与公钥验收步骤](./authentication.md#oidc-gateway-check)核对实际公开入口。

#### 附件路由

- 附件业务受控读取口径已经切换到 `/_assets/attachments/{id}` 与 `/_assets/attachments/{id}/thumbnail`。
- `Radish.Gateway/appsettings.json` 当前已内建 `/_assets/attachments/** -> Radish.Api` 路由，避免该路径落到前端兜底路由。
- 如果系统前面还有 `Nginx / Traefik / Caddy`，仍需确保该路径被继续放行到 Gateway，而不是被前端静态站点或默认首页吞掉。
- Gateway 与 API 均不得代理或静态暴露整个 `/uploads/**` 用户存储根目录；只保留 `/uploads/DefaultIco/**` 可信内置资产。业务附件必须经过 `/_assets/attachments/**` 的状态与访问权限判定。
- `/_assets/attachments/**` 是受控附件路由：Gateway 只负责转发，API 统一检查启用 / 删除状态和业务域授权。普通私有附件允许上传者或 `System / Admin` 读取；Chat 附件默认私有并按频道 / 消息访问权判定，管理员角色不自动穿透私聊；Wiki 附件默认私有并按当前正文、草稿、Revision 和实时文档 ACL 判定，`System / Admin` 角色本身不构成穿透权限。临时 token 使用独立的 `DownloadByToken` 入口，但消费前仍复用当前附件访问判定。`/uploads/DefaultIco/**` 只从 `${FileStorage:Local:BasePath}/DefaultIco`（默认 `DataBases/Uploads/DefaultIco`）提供版本内置图标。

#### 配置真相源

普通 Web 会话 Cookie 只随 `/web/session/**` 发往 Auth。短效登录关联 Cookie 还随 `/Account/Login` 和 `/connect/authorize` 发往 Auth，供交互登录绑定。其他上游只接收原有 Cookie。[同源会话方案](../features/auth-session-overnight-recovery-plan.md#web-session-repair)

- 完整路由、顺序、变换与集群地址只以 `Radish.Gateway/appsettings.json` 为准；本页的路由表用于解释职责，不复制整段易漂移配置。
- 当前主线不维护独立 Docs 前端或旧 Docs 下游服务；固定项目文档由 `Radish.Api` 同步给 WebOS“文档”应用，Gateway 只保留 `/scalar` 等 API 文档入口。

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

Gateway 当前已经收束为开发、测试、生产三种明确形态：

#### 开发运行

- 默认通过 IDE、`dotnet run` 或启动脚本运行。
- 使用本地开发证书，主入口为 `https://localhost:5000`。
- `http://localhost:5001` 仅用于本地 `https` Profile 的重定向辅助端口。

#### 测试部署

- 使用 `Deploy/docker-compose.yaml`。
- 入口通常写成测试域名的 HTTPS 地址，对应变量见 `Deploy/.env.example`。
- Gateway 容器内部仅监听 `http://+:5000`，并通过 `GatewayRuntime__EnableHttpsRedirection=false` 避免在反代链路里错误重定向。
- 外部 `Nginx / Traefik / Caddy` 提供测试域名的 HTTPS 入口；测试部署不再由 Gateway 容器直接终止 TLS。

#### 生产部署

- 使用 `Deploy/docker-compose.yaml`。
- 外部 `Nginx / Traefik / Caddy` 提供真实域名的 HTTPS 入口。
- Gateway 容器内部仅监听 `http://+:5000`，并通过 `GatewayRuntime__EnableHttpsRedirection=false` 避免在反代链路里错误重定向。
- `RADISH_PUBLIC_URL` 必须与真实外部访问域名完全一致，否则 OIDC 回调、CORS 与门户跳转都会漂移。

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

Gateway 使用 YARP 实现反向代理，支持以下功能：

**路由匹配**：
- 基于路径模式匹配（支持通配符 `{**catch-all}`）
- 路由优先级控制（`Order` 参数）
- 自动转发请求头和查询参数

**路径转换**：
- 当前正式路由默认保留原始路径；Console 必须把 `/console/**` 原样交给配置了 `base: '/console/'` 的 Vite 宿主
- 只有下游明确以根路径承载且契约要求去前缀时才允许 `PathRemovePrefix`，不得把它套用到当前 Console 路由

**请求头转换**：
- `X-Forwarded-*` 头注入（Host、Proto、For）
- `RequestHeaderOriginalHost`：保留原始 Host（WebSocket 支持）

**协议支持**：
- HTTP/HTTPS
- WebSocket（用于 Vite HMR）

### 2. 健康检查

Gateway 提供健康检查端点，监控自身和下游服务状态。

**端点**：
- `/health` - 最小后端宿主链健康检查端点
- `/healthz` - 更完整的下游观测端点，返回结构化 JSON 便于人工排障

**检查项**：
1. **`/health`**：当前用于最小宿主链检查，默认只看 `api-service` 与 `auth-service`
2. **`/healthz`**：当前用于更完整的下游观测，除最小宿主链外，还会纳入 `console-service`，并输出整体状态、时间戳、耗时和每个下游条目的明细
3. **Console 服务**：当前在 `healthz` 中继续观测；探活目标收束为前端健康端点 `/healthz`，本地未启动时默认记为 `Degraded`，不再影响 `health` 的最小可用结论

**配置示例**：

```csharp
// Program.cs 中的健康检查配置
var healthChecksBuilder = builder.Services.AddHealthChecks();

// 添加下游 API 服务健康检查
if (!string.IsNullOrEmpty(apiBaseUrl) && !string.IsNullOrEmpty(apiHealthPath))
{
    var apiHealthUrl = $"{apiBaseUrl.TrimEnd('/')}{apiHealthPath}";
    healthChecksBuilder.AddUrlGroup(
        new Uri(apiHealthUrl),
        name: "api-service",
        tags: ["downstream", "api", "minimal"]);
}
```

**响应格式**：

- `/health`：继续保持轻量探活语义，默认返回纯文本 `Healthy / Degraded / Unhealthy`
- `/healthz`：返回结构化 JSON，适合人工分诊或二次采集

```json
{
  "status": "Degraded",
  "generatedAtUtc": "2026-04-05T03:35:12.3456789+00:00",
  "totalDuration": "00:00:00.0876543",
  "totalDurationMs": 87.65,
  "entries": [
    {
      "name": "api-service",
      "status": "Healthy",
      "description": null,
      "duration": "00:00:00.0210000",
      "durationMs": 21,
      "tags": ["downstream", "api", "minimal"],
      "exception": null
    },
    {
      "name": "console-service",
      "status": "Degraded",
      "description": null,
      "duration": "00:00:00.0310000",
      "durationMs": 31,
      "tags": ["downstream", "console", "extended"],
      "exception": "No such host is known."
    }
  ]
}
```

### 3. CORS 配置

Gateway 是默认公开入口，但 `Api / Auth / Gateway` 三个宿主都会注册同源的 CORS 策略。

- 开发运行：继续读取各自 `appsettings.json` 里的 `Cors:AllowedOrigins`
- 测试部署 / 生产部署：优先从 `RADISH_PUBLIC_URL` 推导单一公开入口 origin，并让三宿主保持一致
- 不建议再用 `Cors__AllowedOrigins__0` 这类单索引环境变量覆盖部署态 CORS，否则默认数组项可能残留旧端口

**配置**：

```json
{
  "Cors": {
    "AllowedOrigins": [
      "http://localhost:3000",
      "https://localhost:3000",
      "http://localhost:3100",
      "https://localhost:3100"
    ]
  }
}
```

**策略**：
- 允许指定的源（Origins）
- 允许所有方法（GET、POST、PUT、DELETE 等）
- 允许所有请求头
- 允许携带凭据（Credentials）

部署态下，`Gateway / Auth / Api` 的 CORS 配置应收敛到同一个公开入口，例如 `https://radish.example.com`。启动摘要只记录来源数量，具体来源应核对配置，并在获授权的运行验证中检查 HTTP 响应，不能从数量推断地址正确。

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

**方式 1：使用启动脚本（推荐）**

```bash
# Windows PowerShell
pwsh ./start.ps1
# 选择选项 9: Gateway + Auth + API

# Linux/macOS
./start.sh
# 选择选项 9: Gateway + Auth + API
```

**方式 2：手动启动**

```bash
# 终端 1：启动 API
dotnet run --project Radish.Api/Radish.Api.csproj

# 终端 2：启动 Auth
dotnet run --project Radish.Auth/Radish.Auth.csproj

# 终端 3：启动 Gateway
dotnet run --project Radish.Gateway/Radish.Gateway.csproj

# 终端 4：启动前端（可选）
npm run dev --workspace=radish.client

# 终端 5：启动控制台（可选）
npm run dev --workspace=radish.console
```

**方式 3：使用 dotnet watch（热重载）**

```bash
dotnet watch --project Radish.Gateway/Radish.Gateway.csproj
```

### 访问地址

启动后，访问以下地址：

| 服务 | 地址 | 说明 |
|------|------|------|
| **Gateway 门户** | https://localhost:5000/ | 服务门户首页 |
| **前端应用** | https://localhost:5000/ | 纯 Web 默认入口（当前进入 `/discover`） |
| **WebOS 保留入口** | https://localhost:5000/desktop | 工作台保留入口（通过 Gateway） |
| **API 接口** | https://localhost:5000/api/... | 业务 API（通过 Gateway） |
| **Scalar 文档** | https://localhost:5000/scalar | API 文档（通过 Gateway） |
| **Hangfire 面板** | https://localhost:5000/hangfire | 定时任务面板（通过 Gateway） |
| **管理控制台** | https://localhost:5000/console | 管理后台（通过 Gateway） |
| **健康检查** | https://localhost:5000/health | 最小后端宿主链健康检查 |
| **扩展健康检查** | https://localhost:5000/healthz | 更完整的下游观测入口 |

**直连下游服务（仅用于调试）**：

| 服务 | 地址 | 说明 |
|------|------|------|
| API 直连 | http://localhost:5100 | 绕过 Gateway 直连 API |
| Auth 直连 | http://localhost:5200 | 绕过 Gateway 直连 Auth |
| 前端 dev | http://localhost:3000 | 前端开发服务器 |
| Console dev | http://localhost:3100 | 控制台开发服务器 |

### Android 模拟器访问 Gateway

Flutter Android 开发态也应通过 Gateway 统一访问后端，默认入口保持为 `https://localhost:5000`，不要改成 API 直连 `http://localhost:5100`。

Android 模拟器里的 `localhost` 默认指向模拟器自身。为了让模拟器访问宿主机 Gateway，同时保持本地开发 HTTPS 证书的 `localhost` 主机名一致，启动 Flutter Android 应用前需要执行 ADB 反向端口映射：

```powershell
adb reverse tcp:5000 tcp:5000
```

如果 `adb` 不在 `PATH` 中，可使用 Android SDK 的完整路径执行，例如：

```powershell
D:\MyKits\android\platform-tools\adb.exe reverse tcp:5000 tcp:5000
```

不建议把 Android 模拟器入口改成 `https://10.0.2.2:5000`。该地址虽然能指向宿主机，但请求主机名会变成 `10.0.2.2`，与 Gateway 本地开发证书默认的 `localhost` 主机名不一致，容易在 TLS 握手阶段出现 `HandshakeException` 或 `Connection terminated during handshake`。

`adb reverse` 只提供端口转发。多台设备并用时按设备序列号和实际端口分别核对映射。登录前另查 [Auth 的实例配置](./configuration.md#native-discovery)、Gateway 监听和证书链。[双 AVD 实测](../records/f4-flutter-native-android-dual-instance-2026-12-17.md)中，Chrome 接受用户 CA 后原包仍无法验证站点。保留转发而关闭 Gateway 时也曾出现证书提示，排查时先确认服务可达。

### 添加新路由

如果需要添加新的路由规则，编辑 `Radish.Gateway/appsettings.json`：

```json
{
  "ReverseProxy": {
    "Routes": {
      "new-service-route": {
        "ClusterId": "new-service-cluster",
        "Match": {
          "Path": "/new-service/{**catch-all}"
        },
        "Transforms": [
          // 可选：添加请求头转换
          { "RequestHeader": "X-Custom-Header", "Set": "value" }
        ]
      }
    },
    "Clusters": {
      "new-service-cluster": {
        "Destinations": {
          "new-service": {
            "Address": "http://localhost:5300"
          }
        }
      }
    }
  }
}
```

**重启 Gateway** 使配置生效：

```bash
# 如果使用 dotnet watch，会自动重启
# 否则手动重启
dotnet run --project Radish.Gateway/Radish.Gateway.csproj
```

### 调试技巧

**1. 查看 YARP 路由日志**

本地排障先按[日志系统](./logging.md)核对 Serilog 与各输出的级别配置；临时覆盖放入不提交的 `appsettings.Local.json`。降低级别不会恢复已治理来源的原始 URI、请求头或异常文本。候选链仍按公共策略过滤，生产策略不输出 Debug / Trace；提高框架详细度不等于取得真实网络验收。

**2. 测试路由转发**

```bash
# 测试 API 路由
curl -X GET https://localhost:5000/api/v2/Test/Hello

# 测试健康检查
curl https://localhost:5000/health

# 测试 OIDC 登录页面
curl https://localhost:5000/Account/Login

# 测试固定文档同步与文档应用
```

**3. 验证 CORS 配置**

```bash
# 使用浏览器开发者工具查看 CORS 响应头
# 或使用 curl 测试
curl -H "Origin: http://localhost:3000" \
     -H "Access-Control-Request-Method: POST" \
     -H "Access-Control-Request-Headers: Content-Type" \
     -X OPTIONS \
     https://localhost:5000/api/v2/Test/Hello
```

**4. 检查健康状态**

```bash
# 查看最小宿主链状态
curl https://localhost:5000/health

# 查看更完整的下游观测状态
curl https://localhost:5000/healthz | jq

# 输出示例
{
  "status": "Degraded",
  "generatedAtUtc": "2026-04-05T03:35:12.3456789+00:00",
  "totalDuration": "00:00:00.0234567",
  "totalDurationMs": 23.46,
  "entries": [
    {
      "name": "api-service",
      "status": "Healthy",
      "tags": ["downstream", "api", "minimal"]
    },
    {
      "name": "auth-service",
      "status": "Healthy",
      "tags": ["downstream", "auth", "minimal"]
    },
    {
      "name": "console-service",
      "status": "Degraded",
      "tags": ["downstream", "console", "extended"]
    }
  ]
}
```

## 部署指南

### Docker 与 Compose

当前仓库的 Gateway 镜像入口已经与本地容器验证、测试和生产部署策略绑定：

- `Radish.Gateway/Dockerfile` 会在运行时镜像中安装 `openssl`
- 镜像会复制 `Scripts/docker/gateway-entrypoint.sh`
- 最终入口不是直接 `dotnet Radish.Gateway.dll`，而是先执行入口脚本；本地容器验证可继续生成 / 复用开发 TLS 证书，测试与生产默认走容器内 HTTP

只有在本地容器验证或手动验证镜像入口时，才需要显式构建本地镜像，例如：

```bash
docker compose -f Deploy/docker-compose.local.yaml build gateway
```

测试部署与生产部署默认应直接拉取 `GHCR` 中已构建好的镜像，不再推荐在部署机单独 `docker build` 或 `docker run` Gateway 容器，而是直接使用仓库现成编排：

```bash
# 测试 / 生产部署
cd Deploy
docker compose config
docker compose pull
docker compose up -d
```

这样可以保证：

- Gateway 公开地址、CORS、前端运行时回退地址保持一致
- 测试与生产都由外层反向代理终止 TLS，Gateway 容器内保持 HTTP
- 生产环境不会误把 Gateway 配成容器内 HTTPS
- Auth 的 OIDC 证书与 Gateway 的公开入口口径不会分叉

### 生产环境注意事项

1. **TLS / HTTPS 职责划分**：
   - 测试与生产部署：TLS 由外部 `Nginx / Traefik / Caddy` 终止，Gateway 容器内仅提供 HTTP
   - 只有本地容器验证可由 Gateway 使用开发证书直接提供 HTTPS
   - 若生产反代层已经处理 HTTPS，不要再要求 Gateway 容器额外暴露 `5001` 或自行做 TLS 重定向

2. **性能优化**：
   - 启用 HTTP/2
   - 配置响应压缩（Gzip/Brotli）
   - 静态资源使用 CDN

3. **安全加固**：
   - 配置 CORS 白名单（通常与 `RADISH_PUBLIC_URL` 保持同源）
   - 在外部反代层补充速率限制（Rate Limiting）与 WAF 规则
   - 确保 `X-Forwarded-*` 头与 WebSocket 升级在反代层正确透传

4. **高可用**：
   - 部署至少 2 个 Gateway 实例
   - 使用负载均衡器（Nginx/HAProxy/云负载均衡）
   - 配置健康检查和自动重启

5. **监控告警**：
   - 集成 Prometheus + Grafana 监控
   - 日志汇聚按[统一日志专题](../features/unified-logging-governance-design.md)推进，当前尚未切换生产链路
   - 设置关键指标告警（QPS、错误率、延迟）

## 常见问题

### Q1: Gateway 启动失败，提示端口被占用

**A**: 检查端口 5000/5001 是否被其他进程占用：

```bash
# Windows
netstat -ano | findstr :5000

# Linux/macOS
lsof -i :5000
```

**解决方案**：
1. 关闭占用端口的进程
2. 或修改 Gateway 监听端口（在 `Program.cs` 或环境变量中配置）

### Q2: 通过 Gateway 访问 API 返回 502 Bad Gateway

**A**: 检查后端服务是否正常运行：

```bash
# 测试 API 服务
curl http://localhost:5100/health

# 测试 Auth 服务
curl http://localhost:5200/health
```

**常见原因**：
- 后端服务未启动
- 后端服务地址配置错误
- 网络连接问题（防火墙、Docker 网络）

**解决方案**：
1. 确保后端服务已启动
2. 检查 `DownstreamServices` 配置是否正确
3. 检查 `ReverseProxy.Clusters` 配置是否正确

### Q3: OIDC 登录后重定向失败

**A**: 检查以下配置：

1. **Auth 服务的 Client 配置**：确保 `RedirectUris` 包含 Gateway 地址
2. **前端 OIDC 配置**：确保 `authority` 和 `redirect_uri` 使用 Gateway 地址
3. **X-Forwarded-* 头**：确保 Auth 路由配置了正确的请求头转换

**示例配置**：

```json
{
  "ReverseProxy": {
    "Routes": {
      "auth-account-route": {
        "Transforms": [
          { "RequestHeader": "X-Forwarded-Host", "Set": "{host}" },
          { "RequestHeader": "X-Forwarded-Proto", "Set": "{scheme}" },
          { "RequestHeader": "X-Forwarded-For", "Append": "{RemoteIpAddress}" }
        ]
      }
    }
  }
}
```

### Q4: Console 路由无法正常工作

**A**: 检查以下配置：

1. **路径转发**：确认没有配置 `PathRemovePrefix`，下游仍收到 `/console/**`
2. **Vite base 配置**：确保 Console 的 `vite.config.ts` 中 `base: '/console/'`
3. **WebSocket 支持**：确保配置了 `RequestHeaderOriginalHost`

**正确配置**：

```json
{
  "console-route": {
    "ClusterId": "consoleCluster",
    "Match": { "Path": "/console/{**catch-all}" },
    "Transforms": [
      { "RequestHeaderOriginalHost": "true" }
    ]
  }
}
```

### Q5: 如何在开发时绕过 Gateway 直连 API？

**A**: 修改前端环境变量：

```bash
# .env.development.local
VITE_API_BASE_URL=http://localhost:5100
```

**注意**：直连模式下需要在 API 服务中配置 CORS，允许前端域名访问。

### Q6: Cookie SecurePolicy 配置问题

**A**: 如果遇到 Cookie 无法正确设置的问题（特别是 `SameSite=None` 的 Cookie），需要检查 Cookie SecurePolicy 配置。

**问题原因**：
- `SameSite=None` 要求 Cookie 必须设置 `Secure=true`
- 如果 `SecurePolicy` 设置为 `SameAsRequest`，在 HTTP 环境下会导致 Cookie 无法正确设置

**解决方案**：

在 Auth 服务的 `Program.cs` 中，将 Cookie SecurePolicy 设置为 `Always`：

```csharp
builder.Services.ConfigureApplicationCookie(options =>
{
    options.Cookie.SameSite = SameSiteMode.None;
    options.Cookie.SecurePolicy = CookieSecurePolicy.Always; // 改为 Always
});
```

**相关提交**：参见 commit `b91b035` - fix(auth): 修复 Cookie SecurePolicy 配置

### Q7: SignalR WebSocket 连接失败

**A**: 如果 SignalR 实时通知无法正常工作，检查以下配置：

**1. 检查 WebSocket 支持**

确保 Gateway 路由配置了 `RequestHeaderOriginalHost` 转换：

```json
{
  "frontend-route": {
    "Transforms": [
      { "RequestHeaderOriginalHost": "true" }
    ]
  }
}
```

**2. 检查认证状态**

同源 Web 已登录时使用 `/hub/web/{notification,chat,comment}` 和 `radish-web` bearer。令牌到期会触发断开，客户端取得新令牌后重连。旧客户端继续使用 `/hub/{notification,chat,comment}`，游客评论使用 `/hub/comment`。排障时核对当前会话模式、协商请求路径、响应状态及重连结果。[普通 Web Hub](../features/auth-session-overnight-recovery-plan.md#普通-web-前端与实时连接)

**3. 检查 CORS 配置**

确保 Gateway 的 CORS 配置允许前端域名：

```json
{
  "Cors": {
    "AllowedOrigins": [
      "http://localhost:3000",
      "https://localhost:3000"
    ]
  }
}
```

**4. 检查防火墙和代理**

- 确保防火墙允许 WebSocket 连接
- 如果使用反向代理（如 Nginx），确保配置了 WebSocket 支持

**相关文档**：
- [认证服务统一指南](./authentication-service.md)
- [前端设计文档](../frontend/design.md)

### Q6: Gateway 日志在哪里查看？

**A**: 日志输出位置：

- **控制台**：启动 Gateway 的终端窗口
- **文件**：`Logs/Radish.Gateway/Log.txt`（按天滚动）
- **后续汇聚**：按[统一日志专题](../features/unified-logging-governance-design.md)接入独立 collector、文件与内网 API 持久化及 Console 查询；尚未完成生产切换

### Q7: 如何添加新的后端服务？

**A**: 按以下步骤操作：

1. 在 `appsettings.json` 的 `ReverseProxy.Routes` 中添加路由规则
2. 在 `ReverseProxy.Clusters` 中添加目标集群
3. 重启 Gateway 服务

**示例**：

```json
{
  "ReverseProxy": {
    "Routes": {
      "new-service-route": {
        "ClusterId": "new-service-cluster",
        "Match": { "Path": "/new-service/{**catch-all}" }
      }
    },
    "Clusters": {
      "new-service-cluster": {
        "Destinations": {
          "new-service": { "Address": "http://localhost:5300" }
        }
      }
    }
  }
}
```

### Q8: Gateway 会成为性能瓶颈吗？

**A**: 理论上会增加一跳延迟（通常 <5ms），但通过以下优化可以忽略：

- 使用 Kestrel 高性能服务器
- 启用 HTTP/2
- 静态资源直接走 CDN，不经过 Gateway
- 热点接口可以缓存在 Gateway 层

### Q9: 如何避免 Gateway 单点故障？

**A**：
- 部署至少 2 个 Gateway 副本
- 前置 Nginx/HAProxy 做负载均衡和健康检查
- 使用容器编排（Docker Swarm / Kubernetes）自动重启

## 参考资料

- [YARP 官方文档](https://microsoft.github.io/reverse-proxy/)
- [ASP.NET Core 健康检查](https://learn.microsoft.com/en-us/aspnet/core/host-and-deploy/health-checks)
- [Serilog 文档](https://serilog.net/)
- [Radish 认证指南](./authentication.md)
- [Radish 配置指南](./configuration.md)
- [Radish 部署指南](/deployment/guide)
