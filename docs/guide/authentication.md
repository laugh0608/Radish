---
maintenance: living
---

# 鉴权与授权指南

Radish 采用 **OIDC（OpenID Connect）** 架构实现统一身份认证，基于 **OpenIddict** 构建认证服务器。本文档梳理整体架构、配置要点与扩展方式。

> **相关文档**：本文档专注于认证的技术实现细节。关于密码安全与用户密码存储策略，请参阅 [密码安全](./password-security.md)。关于 Gateway 架构与服务集成，请参阅 [Gateway 服务网关](./gateway.md)。关于运行时代码如何彻底摆脱分散 Claim 解析，请参阅 [身份语义收敛与 Claim 治理设计](/architecture/identity-claim-convergence) 与 [身份语义收敛迁移计划](/guide/identity-claim-migration)。

## 1. 架构概览

### 1.1 系统拓扑

公开入口为 [Radish.Gateway](./gateway.md)。本机默认使用 `https://localhost:5000`，部署时使用本实例的公开地址。

| 入口 | 处理方 | 职责 |
| --- | --- | --- |
| `/Account/**`、`/connect/**`、`/web/session/**` | Radish.Auth（本机 5200） | 交互登录、OIDC 与普通 Web 会话 |
| `GET /.well-known/openid-configuration`、`GET /.well-known/jwks` | Radish.Auth（本机 5200） | 公开协议元数据与签名公钥 |
| `/api/**`、`/scalar/**` | Radish.Api（本机 5100） | 业务授权、资源与 API 文档 |
| `/console/**`、其余前端路径 | Console、Client（本机 3100、3000） | 控制台与社区 Web |
| 原生登录回调 | 系统浏览器 → Flutter | `radish://oidc/callback` 登录，`radish://oidc/logout-complete` 退出 |

### 1.2 核心优势

- **单点登录（SSO）**。同一实例内可以复用有效的浏览器登录状态，各客户端仍需完成各自的授权流程。
- **标准化协议**：遵循 OAuth 2.0 / OIDC 规范，便于集成第三方身份提供商
- **安全性**：支持 PKCE、Refresh Token 轮换、Token 撤销
- **可扩展性**：认证服务可独立水平扩展

<a id="oidc-metadata"></a>

## 2. OIDC 端点

[Auth 配置](https://github.com/RadishIntelligence/Radish/blob/dev/src/Radish.Auth/Program.cs)决定协议端点。Gateway 将标准发现和公钥请求通过[两条精确路由](./gateway.md#oidc-discovery)交给 OpenIddict。客户端从预期签发方读取发现文档，核对 `issuer` 后按实际 `jwks_uri` 取公钥。

[原生实例发现](../frontend/client-server-connection-plan.md#discovery)使用独立的 `GET /connect/radish-instance`。它只声明产品、实例 UUID、签发方、兼容版本和能力，默认关闭。Flutter 从已验证的 Gateway 派生授权和令牌地址。

| 端点 | 路径 | 说明 |
| --- | --- | --- |
| 发现文档 | `GET /.well-known/openid-configuration` | OIDC 配置元数据 |
| JWKS | `GET /.well-known/jwks` | 签名公钥集，由发现文档给出地址 |
| 授权 | `/connect/authorize` | 用户授权入口（浏览器重定向） |
| Token | `/connect/token` | 获取/刷新 Access Token |
| 用户信息 | `/connect/userinfo` | 获取当前用户信息 |
| 登出 | `/connect/endsession` | 结束 OIDC 会话 |
| 撤销 | `/connect/revoke` | 撤销 Token |
| 内省 | `/connect/introspect` | 查询令牌状态，API 的默认验签方式见[资源服务器配置](#api-jwt-validation) |

## 3. 授权类型

### 3.1 Authorization Code + PKCE（推荐）

适用于前端 SPA、移动 App 等公开客户端。

```
┌────────┐                              ┌────────────┐                    ┌──────────┐
│ Client │                              │ Auth Server│                    │   API    │
└───┬────┘                              └─────┬──────┘                    └────┬─────┘
    │                                         │                                │
    │ 1. 生成 code_verifier + code_challenge  │                                │
    │ ──────────────────────────────────────> │                                │
    │ 2. 重定向到 /connect/authorize          │                                │
    │                                         │                                │
    │ 3. 用户登录并授权                        │                                │
    │ <────────────────────────────────────── │                                │
    │ 4. 返回 authorization_code              │                                │
    │                                         │                                │
    │ 5. POST /connect/token                  │                                │
    │    (code + code_verifier)               │                                │
    │ ──────────────────────────────────────> │                                │
    │ 6. 返回 access_token + refresh_token    │                                │
    │ <────────────────────────────────────── │                                │
    │                                         │                                │
    │ 7. 调用 API (Bearer token)              │                                │
    │ ────────────────────────────────────────────────────────────────────────>│
    │ 8. 返回资源                              │                                │
    │ <────────────────────────────────────────────────────────────────────────│
```

### 3.2 Client Credentials

用于获得授权的服务间调用。下例中的 `radish-background-service` 是示意名称，Auth 不会自动为它登记客户端。

```csharp
// 请求示例
POST /connect/token
Content-Type: application/x-www-form-urlencoded

grant_type=client_credentials
&client_id=radish-background-service
&client_secret=xxx
&scope=radish-api
```

### 3.3 Refresh Token

用于无感续期 Access Token。

```csharp
POST /connect/token
Content-Type: application/x-www-form-urlencoded

grant_type=refresh_token
&client_id=radish-client
&refresh_token=xxx
```

## 4. 客户端注册

[Auth 启动登记](https://github.com/RadishIntelligence/Radish/blob/dev/src/Radish.Auth/OpenIddict/OpenIddictSeedHostedService.cs)使用 [OidcPublicEndpoints](https://github.com/RadishIntelligence/Radish/blob/dev/src/Radish.Common/HttpContextTool/OidcPublicEndpoints.cs) 解析 `OpenIddict:Server:Issuer`。公开 Gateway 默认为 `https://localhost:5000`。部署时使其与 `RADISH_PUBLIC_URL` 一致。登记依据是部署配置，不能从原生客户端输入的服务器地址新增回调。

### 4.1 Scalar API 文档

`radish-scalar` 使用授权码、显式同意和公开入口的 `/scalar/oauth2-callback`。页面发起授权时使用 PKCE S256。见 [Scalar OAuth 配置](#scalar-oauth)。

### 4.2 Web、控制台与 Flutter

| 客户端 | 用途 | 登录回调 |
| --- | --- | --- |
| `radish-client` | 旧 Web 与 WebOS | 公开入口的 `/oidc/callback`，另保留本地 3000 开发入口 |
| `radish-client` | Android、iOS、macOS 共用授权码和刷新流程 | `radish://oidc/callback`，实例切换不新增 client ID |
| `radish-console` | 管理控制台 | 公开入口的 `/console/callback`，另保留本地 3100 开发入口 |
| [`radish-web`](https://github.com/RadishIntelligence/Radish/blob/dev/src/Radish.Auth/OpenIddict/WebAuthClient.cs) | 显式启用普通 Web 同源会话时登记的机密客户端 | `/web/session/callback` 由 Auth 换码 |

### 4.3 后台服务（Client Credentials）

服务端允许 `client_credentials` 流程。调用方需要单独登记机密客户端及获准的授权类型和作用域。Flutter 沿用公开客户端，应用包不持有机密客户端的密钥。

### 4.4 客户端动态管理

客户端存储在 OpenIddict 数据库中，支持通过 API 动态管理。

#### 数据存储

客户端数据使用 **OpenIddict 的 Properties 字段**（`ImmutableDictionary<string, JsonElement>`）存储扩展信息：

**系统字段**（用于客户端管理）：
- **IsDeleted**：软删除标记（`"true"` / `"false"`）
- **CreatedAt** / **CreatedBy**：创建时间和创建者 ID
- **UpdatedAt** / **UpdatedBy**：更新时间和更新者 ID
- **DeletedAt** / **DeletedBy**：删除时间和删除者 ID

**展示字段**（用于登录页面和客户端信息展示）：
- **description**：客户端描述信息，如"Radish 社区平台前端应用"
- **developerName**：开发者/团队名称，如"Radish Team"
- **logo**：客户端图标 URL（可选）

#### 客户端扩展属性配置

在客户端初始化时，可通过 `OpenIddictApplicationDescriptor.Properties` 设置扩展属性：

```csharp
var descriptor = new OpenIddictApplicationDescriptor
{
    ClientId = "radish-client",
    DisplayName = "Radish Web Client",
    ConsentType = OpenIddictConstants.ConsentTypes.Explicit,
    // ... 其他配置 ...
};

// 添加扩展属性（存储为 JSON 元素）
descriptor.Properties["description"] = JsonSerializer.SerializeToElement("Radish 社区平台前端应用");
descriptor.Properties["developerName"] = JsonSerializer.SerializeToElement("Radish Team");
descriptor.Properties["logo"] = JsonSerializer.SerializeToElement("https://example.com/logo.png");

await applicationManager.CreateAsync(descriptor);
```

**登录页面展示**：

当用户访问登录页时，Auth Server 会从 `ReturnUrl` 中提取 `client_id` 参数，查询客户端信息并展示：
- 客户端图标（logo）或首字母缩写
- 客户端显示名称（DisplayName）
- 客户端 ID（ClientId）
- 客户端描述（description）
- 开发者名称（developerName）
- 登录页不展示内置测试账号提示；本地或受控测试环境如需开发演示账号，必须通过 `DbMigrate` 开发默认用户种子显式创建

如果无法解析 `client_id` 或客户端不存在，将显示"未知的客户端"。

**注意事项**：
- URL 解析时不应对整个 ReturnUrl 解码（避免 `redirect_uri` 参数干扰）
- 使用 `QueryHelpers.ParseQuery` 解析查询字符串（自动处理 URL 编码）
- 扩展属性通过 `IOpenIddictApplicationManager.GetPropertiesAsync` 获取

所有审计字段使用 ISO 8601 格式存储（`DateTime.UtcNow.ToString("O")`）。

#### 管理 API

客户端管理 API 位于 **Radish.Api** 项目（`/api/v1/Client/*`），先要求 `AuthorizationPolicies.Client`，再按 Console 动作级权限裁决。列表查询直接在 OpenIddict EF Core 存储中完成软删除过滤、Client ID / 显示名称搜索、稳定排序和分页；`pageSize` 范围为 `1-100`。

| 方法 | 端点 | 说明 | 权限 |
|------|------|------|------|
| GET | `/api/v1/Client/GetClients` | 获取客户端列表（分页、搜索） | `console.applications.view` |
| GET | `/api/v1/Client/GetClient/{id}` | 获取客户端详情 | `console.applications.view` 或 `console.applications.edit` |
| POST | `/api/v1/Client/CreateClient` | 创建客户端 | `console.applications.create` |
| PUT | `/api/v1/Client/UpdateClient/{id}` | 更新客户端 | `console.applications.edit` |
| DELETE | `/api/v1/Client/DeleteClient/{id}` | 删除客户端（软删除） | `console.applications.delete` |
| POST | `/api/v1/Client/ResetClientSecret/{id}` | 轮换 Secret | `console.applications.reset-secret` |

列表与详情中的 `grantTypes / scopes / redirectUris / postLogoutRedirectUris` 均为数组，并显式返回 `clientType`（`public / confidential`）、`consentType` 和 `requirePkce`。软删除记录仍占用 OpenIddict Client ID 唯一索引，当前不能直接复用。

#### 创建客户端示例

```http
POST https://localhost:5000/api/v1/Client/CreateClient
Content-Type: application/json
Authorization: Bearer {admin_token}

{
  "clientId": "third-party-app",
  "displayName": "第三方游戏社区",
  "clientType": "confidential",
  "consentType": "explicit",
  "requirePkce": true,
  "redirectUris": [
    "https://game-community.example.com/callback"
  ],
  "postLogoutRedirectUris": [
    "https://game-community.example.com"
  ],
  "grantTypes": [
    "authorization_code",
    "refresh_token"
  ],
  "scopes": [
    "openid",
    "profile",
    "radish-api"
  ]
}
```

响应：

```json
{
  "success": true,
  "msg": "创建成功",
  "response": {
    "clientId": "third-party-app",
    "clientSecret": "vK8x2mP9nQ4wR7tY5uI3oL6aS1dF0gH8jK2lZ4xC9vB3nM7qW5eR1tY8uI6oP4aS",
    "message": "请妥善保管此密钥，关闭后将无法再次查看"
  }
}
```

> **重要提示**：
> - 机密客户端的 Client Secret 仅在创建或轮换成功后返回一次，无法再次查看
> - 如果丢失密钥，需要使用 `/api/v1/Client/ResetClientSecret/{id}` 轮换；旧密钥会立即失效
> - 公开客户端（`clientType: "public"`）返回 `clientSecret: null`，且不能执行 Secret 轮换
> - `requireClientSecret` 仅保留为旧请求兼容字段；新请求应显式使用 `clientType`

<a id="api-jwt-validation"></a>

## 5. 资源服务器配置

[API 启动逻辑](https://github.com/RadishIntelligence/Radish/blob/dev/src/Radish.Api/Program.cs)根据 [ApiJwtRuntimeProfile](https://github.com/RadishIntelligence/Radish/blob/dev/src/Radish.Api/HealthChecks/ApiJwtRuntimeProfile.cs) 选择验签方式。

- 未配置 `RADISH_PUBLIC_URL` 时，开发模式通过 `Authority=http://localhost:5200` 从 Auth 读取元数据。发现文档本身可读后，仍须核对其中的 `jwks_uri` 对 API 是否可达。
- 配置非空的 `RADISH_PUBLIC_URL` 后，API 从只读挂载加载 Auth 的签名证书并本地验签。需要有效的签发方和签名证书，配置见[部署说明](./configuration.md)。部署态验签成功不能证明 Gateway 已提供发现文档或公钥。
- [验签策略](https://github.com/RadishIntelligence/Radish/blob/dev/src/Radish.Api/Security/ApiJwtValidationPolicy.cs)同时核对签名、有效期、签发方和 `aud=radish-api`，时钟容差为零。API 允许配置的签发方带或不带末尾斜线。Android 与 macOS 的登录回调要求 `iss` 逐字匹配原生发现响应中的 `voIssuer`。
- `Client` 策略另需 `scope` 包含 `radish-api`。角色与动态权限由各接口的策略继续裁决。

## 6. 前端集成

普通 Web 登录入口统一调用 `redirectToLogin()`。开启同源会话后，浏览器通过 HTTPS Gateway 的 `/web/session/*` 登录、恢复和退出。Auth 保管长期凭据，页面在内存中使用短 access token。默认关闭时，旧 Web 仍通过 `/oidc/callback` 与 `/connect/token` 使用 `radish-client`。历史 `/desktop` 与 Flutter 各自沿用原回调。[认证服务接线](./authentication-service.md) · [普通 Web 配置与验收](../features/auth-session-overnight-recovery-plan.md#web-session-repair)

### 6.1 Web 与 Console

- [共享 OIDC 实现](../../frontend/radish.http/src/oidc-callback.ts)根据授权服务器基址生成 `/connect/authorize` 和 `/connect/token`。依赖标准发现的外部客户端仍需单独核对元数据入口。业务 API 统一使用 `@radish/http`。
- 默认 Web 与 Console 的[换码请求和正文读取](authentication-service.md#oidc-exchange-timeout)共用 15 秒。超时后提示重新登录，不重发授权码。授权尝试仍在五分钟后失效。

### 6.2 Flutter 原生客户端

Android、iOS 和 macOS 通过系统浏览器发起授权码流程。Flutter 保存一次性授权尝试，绑定 `state`、PKCE S256、回调地址与发起时间，有效期 15 分钟。授权码由 Flutter 换取令牌。授权尝试与会话使用 Android Keystore 或 Apple Keychain 支持的安全存储。显式退出使用 `/connect/endsession`。

- iOS 继续使用构建站点，支持运行中与冷启动回调。仅在明确启用且目标为回环地址时允许应用内开发证书例外，系统浏览器独立验证 HTTPS。
- [Android](../frontend/client-server-connection-plan.md#android-auth-binding) 与 [macOS](../frontend/client-server-connection-plan.md#auth-binding) 将授权尝试与会话绑定到当前 Gateway 的 origin、实例 UUID 和签发方。构建站点与用户启用的站点都要先通过原生发现。登录成功和错误回调须匹配唯一的 `state` 与 `iss`，复验原站后才消费授权尝试。退出回调须匹配本次退出的 `state`。
- 两端升级后均需重新登录，旧版无绑定的登录记录原地保留。登录回跳只随对应授权尝试生效，最近访问按[实例和账户](../frontend/client-server-connection-plan.md#local-privacy)隔离。切站须先退出。Android 重启时只自动复验已启用站点，未启用的候选须主动验证。
- Android 由 [MainActivity](https://github.com/RadishIntelligence/Radish/blob/dev/clients/radish.flutter/android/app/src/main/kotlin/com/radish/client/MainActivity.kt) 接收回调，关闭 Flutter 默认深链分发。冷启动、恢复前台和收到 `callbackAvailable` 通知时经同一通道取回，待取回调只存内存。旧的外部 `forum_post_id` 缺少实例归属，暂停自动跳转。
- macOS [本机复验候选](../records/f4-flutter-native-macos-session-recovery-2026-12-12.md)新增前台回调通知。通知不携带授权内容，Flutter 仍通过原通道取回一次。冷启动、钥匙串等待和刷新失败的处理见[会话恢复](../features/flutter-native-product-ui-design.md#macos-session-recovery)。

<a id="scalar-oauth"></a>

## 7. Scalar OAuth 配置

Scalar 的授权、兑换、回调及默认 API 服务器均取自 Auth 登记使用的公开 Gateway。[Scalar 配置](https://github.com/RadishIntelligence/Radish/blob/dev/src/Radish.Extension/OpenApiExtension/ScalarSetup.cs)

### 7.1 OpenAPI Security Scheme

`oauth2` 使用 Authorization Code，授权与兑换地址从已登记的公开端点生成。核对 `openid`、`profile` 和 `radish-api` 与 Auth 的 scope 注册一致。

### 7.2 Scalar UI 配置

`radish-scalar` 使用 PKCE S256 和已登记的回调。调整公开 Gateway 时一起核对授权 URL、兑换 URL、回调和默认请求服务器。具体使用步骤见第 15 节。

### 7.3 服务器配置

Scalar 默认向当前公开 Gateway 发送 API 请求。公开地址为回环地址时，页面另提供本地 HTTP Gateway 和 API 直连选项。带授权要求且未允许匿名访问的操作会声明 `oauth2`，页面可在兑换后携带 Bearer Token 读取这些接口。

### 7.4 Auth Server Scopes 注册

**重要**：Auth Server 必须注册允许的 Scopes，否则会报 `invalid_scope` 错误：

```csharp
// Radish.Auth/Program.cs
builder.Services.AddOpenIddict()
    .AddServer(options =>
    {
        // 注册允许的 Scopes
        options.RegisterScopes("openid", "profile", "offline_access", "radish-api");
        // ...
    });
```

### 7.5 Token 生命周期配置

`Radish.Auth/appsettings.json` 为既有客户端设置以下分钟值。实际环境以宿主启动时的配置覆盖为准。

```json
// Radish.Auth/appsettings.json
"OpenIddict": {
  "Server": {
    "AccessTokenLifetime": 5,
    "RefreshTokenLifetime": 25,
    "AuthorizationCodeLifetime": 5
  }
}
```

配置键缺失时，宿主回退为 60 分钟 access token、30 天 refresh token 和 5 分钟授权码。启用同源会话后，`radish-web` 由 Auth 的会话服务另行计算令牌截止。

对应的配置在 `Program.cs` 中会被读取并映射到：

- `options.SetAccessTokenLifetime(...)`
- `options.SetRefreshTokenLifetime(...)`
- `options.SetAuthorizationCodeLifetime(...)`

**注意**：

- 只影响新签发的 Token，已签发的不会变化
- 修改配置后需要重启 Auth 服务
- 做短 Token 测试时，建议搭配 `offline_access` 获取 refresh_token

## 8. Claim 与内部用户模型映射约定

> 截至 **2026-06-24**，身份语义 `Phase 4` 首轮和 `P3-12-B6` 二次收口均已完成：Auth 登录主路径已停止 `ClaimTypes.NameIdentifier`、`ClaimTypes.Name`、`ClaimTypes.Role` 与 `TenantId` 的历史双写输出，并固定为邮箱 + 密码登录；新签发 Token 中 `name` 表示公开展示名，`preferred_username` 表示 `DisplayName#PublicIndex`。运行时代码默认统一到 `CurrentUser` / `ICurrentUserAccessor`；`IHttpContextUser`、`UserClaimReader` 与 `userinfo` 读取侧仍保留输入兼容，用于承接旧 Token / 旧 Cookie 主体。实际迁移策略以 [身份语义收敛与 Claim 治理设计](/architecture/identity-claim-convergence) 和 [身份语义收敛迁移计划](/guide/identity-claim-migration) 为准。

访问令牌（Access Token）由 Radish.Auth 负责签发，Radish.Api 及领域层默认通过 `CurrentUser` / `ICurrentUserAccessor` 获取“当前用户视图”；`IHttpContextUser` 当前只作为兼容层保留。
本节约定 Token 内各 Claim 与内部模型之间的对应关系、运行时读取边界与 `userinfo` 稳定输出口径，避免各处自行约定字段含义。

### 8.1 核心 Claim 约定

| 字段 | 语义 |
| --- | --- |
| `sub`、`tenant_id` | 用户和租户标识。业务授权使用规范化后的身份 |
| `name`、`preferred_username` | 公开显示名与 `DisplayName#PublicIndex` 句柄，均不可用作私有登录凭证 |
| `role`、`scope` | 角色与授权范围分别校验，多角色和多个 scope 分开处理 |
| `jti`、`TenantId` 等旧输入 | 兼容窗口见[保留矩阵](identity-claim-retention-matrix.md)，新代码不继续双写 |

### 8.2 运行时解析规则（CurrentUser / ICurrentUserAccessor）

新入口使用 [CurrentUser 与标准化边界](../architecture/identity-claim-convergence.md)。Controller、Hub 与业务服务不分散解析原始 Claim，禁止以显示名判断权限。历史输入按[迁移计划](identity-claim-migration.md)与[协议消费方](identity-claim-protocol-consumers.md)复核。

### 8.3 与多租户 / 权限体系的关系

Auth 负责签发，API 按角色、权限、租户与具体对象范围授权。仓储继续施加[租户隔离](../architecture/tenant-isolation.md)，不能仅凭前端选中的实例、角色显示或一个公开 ID 放行。

### 8.4 基于 Scope 的动态 Claim Destination 分配

以 `Radish.Auth/Controllers/AuthorizationController.cs` 的 `GetClaimDestinations` 为准。这里只描述已提供 Claim 的投放规则，不能据此推断所有用户均具有相应字段。

| 字段 | Access Token | 进入 ID Token 的 scope 条件 |
| --- | --- | --- |
| `sub` | 是 | `openid` |
| `name` | 是 | `openid` 或 `profile` |
| `email` | 是 | `email` |
| `role`、`preferred_username` | 是 | `profile` |
| `tenant_id` | 是 | 不进入 |
| 已退场的旧双写字段 | 否 | 不进入 |

`offline_access` 用于请求刷新能力，`radish-api` 用于资源访问。授权范围变化时检查客户端注册、签发、userinfo、资源服务器、旧凭据与拒绝路径，执行[身份回归手册](identity-claim-regression-playbook.md)。登录主路径不再签发 `given_name`，历史输入兼容不改变这一结论。

## 9. 多租户支持

### 9.1 租户识别

- 通过 Token 中的 `tenant_id` Claim 识别租户
- Auth Server 在签发 Token 时写入租户信息

### 9.2 租户隔离

```csharp
// Auth 登录主路径写入标准租户 Claim
claims.Add(new Claim(UserClaimTypes.TenantId, user.VoTenantId.ToString()));

// 资源服务器统一读取当前用户语义
var tenantId = currentUserAccessor.Current.TenantId;
```

## 10. 权限与授权

### 10.1 角色-权限模型

延续第二阶段的 RBAC 模型：

```
User -> UserRole -> Role -> RolePermission -> Permission
                      ↓
                 RoleModuleMap -> ApiModule
```

### 10.2 PermissionRequirementHandler

保留动态权限校验逻辑，但运行时统一从 `CurrentUser` 获取角色，而不是直接遍历原始 Claim：

```csharp
var currentUser = httpContext.RequestServices
    .GetRequiredService<ICurrentUserAccessor>()
    .Current;

// 匹配 URL 与角色权限
var url = httpContext.Request.Path.Value;
var hasPermission = PermissionItems
    .Any(p => currentUser.Roles.Contains(p.Role) &&
              Regex.IsMatch(url, p.Url, RegexOptions.IgnoreCase));
```

## 11. 安全最佳实践

### 11.1 Token 安全

- 既有客户端的提交配置为 5 分钟 access token 和 25 分钟 refresh token。60 分钟和 30 天是配置键缺失时的代码回退值。
- 普通 Web 开启同源会话后使用 7 天不活跃窗口、30 天绝对上限和最长 5 分钟的 access token。Auth 轮换服务端凭据，显式退出撤销当前 Web 会话与对应授权。已发出的 access token 仍受原过期点约束。[期限与撤销](../features/auth-session-overnight-recovery-plan.md#web-session-repair)

### 11.2 客户端安全

- 公开客户端（SPA/Mobile）必须使用 PKCE
- 机密客户端使用强密钥，定期轮换
- 严格限制 RedirectUris，避免开放重定向攻击

### 11.3 传输安全

- 全程 HTTPS
- 启用 HSTS
- 普通 Web 的 `__Host-Radish-Web-Session` 使用 `Secure`、`HttpOnly`、`SameSite=Lax` 和 `Path=/`。Auth 站点登录 Cookie 由该宿主单独管理。
- `OpenIddict:Server:AllowInsecureHttp=true` 仅允许在 `Development` 环境显式使用；`Production` / `Staging` 配置为 `true` 时 Auth 将拒绝启动。
- 正式代理链中 TLS 由 Gateway 或外层反代终止，Gateway 必须向 Auth 写入 `X-Forwarded-Proto=https`；Auth 只处理最近一跳 Forwarded Headers，并必须保持不对宿主机直接暴露。

<a id="local-auth-certificate"></a>

### 11.4 OIDC 证书管理

[Auth 默认配置](../../src/Radish.Auth/appsettings.json)用同一份 `certs/dev-auth-cert.pfx` 签名和加密。[Auth](../../src/Radish.Auth/Program.cs) 从内容根目录 `src/Radish.Auth` 解析相对路径。[本地 Compose](../../deploy/docker-compose.local.yaml) 的 API 也使用这份证书验签。仓库内置私钥和口令视为公开，仅限隔离开发环境。测试与生产部署使用各自的证书，Gateway 的 HTTPS 证书独立管理。

2027-01-01 已轮换到期的开发密钥和证书。新证书为 RSA 4096，有效期至 2036-12-29 03:25:36 UTC，用途为数字签名和密钥加密。更新后重启 Auth 和 API，旧令牌或授权码可能失效，请重新登录。参见[登录复验与覆盖配置排查](./operations-runbook.md#local-oidc-certificate)。

`npm run validate:identity` 中的 [AuthDevelopmentCertificateTests](../../tests/Radish.Api.Tests/Security/AuthDevelopmentCertificateTests.cs) 直接读取仓库默认配置，分别检查签名和加密路径、PFX 加载、有效期、RSA 私钥及证书声明的密钥用途。本机配置覆盖不会影响这两项测试。

#### 证书生成示例

1. **生成签名证书（Signing）**：
   ```bash
   openssl genrsa -out auth-signing.key 4096
   openssl req -new -key auth-signing.key -out auth-signing.csr -subj "/CN=radish-auth-signing"
   openssl x509 -req -in auth-signing.csr -signkey auth-signing.key -days 365 -out auth-signing.crt
   openssl pkcs12 -export -out auth-signing.pfx -inkey auth-signing.key -in auth-signing.crt -password pass:ChangeMe!
   ```
2. **生成加密证书（Encryption，可与签名证书分离）**：
   ```bash
   openssl genrsa -out auth-encryption.key 4096
   openssl req -new -key auth-encryption.key -out auth-encryption.csr -subj "/CN=radish-auth-encryption"
   openssl x509 -req -in auth-encryption.csr -signkey auth-encryption.key -days 365 -out auth-encryption.crt
   openssl pkcs12 -export -out auth-encryption.pfx -inkey auth-encryption.key -in auth-encryption.crt -password pass:ChangeMeToo!
   ```
3. **安全处理明文文件**：生成 `.pfx` 后，立即销毁 `.key/.csr/.crt` 明文文件或转存到安全密钥库，仅保留 `.pfx` 与随机密码。
4. **验证内容**：
   ```bash
   openssl pkcs12 -info -in auth-signing.pfx -nokeys
   ```
   确保 PFX 中包含私钥且未过期。

> 可以使用同一个 `.pfx` 兼作签名与加密，但生产环境推荐拆分，以便后续按不同生命周期轮换。

Auth 启动时会在 `Program.cs` 中调用 `LoadOpenIddictCertificate`，相对路径会基于 `builder.Environment.ContentRootPath` 解析成绝对路径，因此在生产环境只需确保证书被挂载到容器内并设置正确的 `OpenIddict__Encryption__*` 环境变量即可。

#### 部署与覆盖配置

- Auth 通过 `OpenIddict__Encryption__UseDevelopmentKeys=false` 启用配置的证书。签名使用 `OpenIddict__Encryption__SigningCertificatePath` 和 `OpenIddict__Encryption__SigningCertificatePassword`，加密使用同前缀的 `EncryptionCertificatePath` 和 `EncryptionCertificatePassword`。
- 启用 `RADISH_AUTH_CERT_AUTO_GENERATE=true` 时，[容器入口](../../scripts/docker/auth-entrypoint.sh)为缺失的证书生成 PFX，已存在的文件继续复用。证书目录应持久化，同一实例的 Auth 副本共享同一组证书。
- 部署态 API 使用同一份签名证书的只读挂载和对应密码，见[资源服务器配置](#api-jwt-validation)。

#### 签名证书轮换核对

1. 为新证书使用独立路径，核对 Auth 和 API 的挂载与配置，保留回退所需材料。两端加载的签名证书不一致时，已签发的令牌可能无法通过验证。
2. 配置切换后分别核对签发端与所有验签端。通过已确认的发现入口检查 `issuer`，从实际 `jwks_uri` 读取公钥标识 `kid`。不要从域名拼接固定的公钥路径。
3. 用新签发的令牌验证受保护 API，并按实际加载的公钥检查旧令牌的处理结果。仅凭 Auth 返回的新 `kid` 无法判断每个 API 实例的验签状态。待切换及回退窗口结束后再处理旧证书。

## 12. 调试与排障

<a id="oidc-gateway-check"></a>

### 12.1 发现文档与签名公钥

运行验收须单独确认。使用已获授权、证书受信任的 HTTPS Gateway，匿名检查每个目标实例。

1. 向公开根地址请求 `GET /.well-known/openid-configuration`，应为 200 和 JSON。核对 `issuer` 与预期签发方逐字一致，注意 OpenIddict 在 HTTPS 根地址末尾保留 `/`。检查授权、换码、退出地址的协议、主机、端口和路径，排除内部主机名及其他实例的地址。
2. 核对返回的 `jwks_uri` 是同一 HTTPS 公开源下的 `/.well-known/jwks`，再按响应中的完整地址匿名 GET。预期 200、JSON、非空 `keys`，其中包含当前 Auth 签名公钥的 `kid`。只记录公钥标识和核对结果。
3. 遇到 HTML 首页、重定向、502 或来源不符，检查[路由与代理头](./gateway.md#oidc-discovery)、Auth 可达性和[公开地址](./configuration.md#oidc-public-origin)。Android 或 macOS 登录前的实例复验失败时，另查 `/connect/radish-instance`、实例 UUID 及客户端对 HTTPS 的信任。标准发现可用时，原生发现仍可能未启用。

本机按 [Auth 开发配置](../../src/Radish.Auth/Properties/launchSettings.json)直接检查宿主元数据时，可在已启动的环境中匿名读取以下地址。

```bash
curl -fsS http://localhost:5200/.well-known/openid-configuration | jq '{issuer, authorization_endpoint, token_endpoint, jwks_uri}'
```

直连响应只能用于排查 Auth。公开入口需要独立完成以上两次 GET。

### 12.2 获取 Token（测试）

使用已登记客户端的授权码流程。本机默认经 `https://localhost:5000/connect/authorize` 登录并通过 `/connect/token` 换码。刷新失败时先区分网络超时与明确的 `invalid_grant`。

### 12.3 验证 Token

在同一实例上核对 `/connect/userinfo` 和受保护的业务 API。两者分别由 Auth 和 API 处理，业务读取还受 audience、scope 和权限约束。诊断记录中不要保存令牌、授权码或会话 Cookie。

### 12.4 常见问题

| 问题 | 可能原因 | 解决方案 |
| --- | --- | --- |
| `invalid_client` | ClientId 未注册或 Secret 错误 | 检查 `OpenIddictSeedHostedService` 中的客户端注册，确认 Id/Secret 与请求一致 |
| `invalid_redirect_uri` | RedirectUri 不匹配 | 确保回调地址与客户端注册的 URI 完全一致（包括协议、端口、路径、末尾 `/`） |
| `invalid_scope` | 请求的 scope 未在 Auth Server 注册，或客户端未声明相应权限 | 在 `Radish.Auth/Program.cs` 中通过 `options.RegisterScopes("openid", "profile", "email", "offline_access", "radish-api")` 注册 scope，并在客户端的 `Permissions` 中添加对应 `Permissions.Prefixes.Scope + "radish-api"` 等配置 |
| `invalid_grant` | 授权码已使用、过期或与当前客户端/redirect_uri 不匹配 | 授权码只能使用一次，确保 `client_id` 与 `redirect_uri` 与原授权请求一致，避免重复使用旧 code |
| Token 验证失败 | Issuer、签名证书或部署模式配置不匹配；使用了旧 JWT Token 调用 OIDC 资源 | 开发运行检查 `Authority=http://localhost:5200`；测试/生产部署检查 `RADISH_PUBLIC_URL`、`OpenIddict__Server__Issuer`、`OpenIddict__Encryption__SigningCertificatePath / SigningCertificatePassword` 与 API 只读挂载是否一致；通过 `.oidc.http` 或前端 OIDC 流程重新获取 Access Token，避免混用旧 JWT 与 OIDC Token |
| 调用需要 `Client` 策略的 API 返回 403 | Access Token 中缺少 `scope=radish-api`；或使用的是不带 scope 的旧登录方式 | 调用 `/connect/authorize` + `/connect/token` 时明确申请 `scope=radish-api`，并使用通过 Gateway/OIDC 获取的 Token 访问需要 `Client` 策略的接口 |
| `/connect/userinfo` 中 `tenant_id` 为空 | 使用了未写入 `tenant_id` 的旧 Token，或 Auth 登录流程未正确设置租户 | 确保通过最新的 Auth 登录入口（`/Account/Login` 或前端 OIDC 流程）获取 Token，并确认登录用户绑定了有效的 TenantId |

### 12.5 登录链路稳定性排障（2026-03-30）

近期针对“标签页长时间后台后重新打开，前端 UI 仍显示已登录，但实际访问已掉登录态；重新输入账号密码后又明显变慢”的场景，当前排障结论和治理口径如下：

- 当前慢点优先按 **Auth 前置登录链路** 排查，而不是先怀疑 `/connect/token`：
  - 用户在 `/Account/Login` 完成业务用户校验与 Cookie 会话建立后，才会继续进入后续 OIDC 授权流程。
  - 如果这里发生等待，用户体感会是“点登录后停顿几十秒才继续”，而不是 Token 端点本身慢。
- 当前已落地的治理点：
  - `IUserService.GetEnabledUserCredentialByEmailAsync(...)` 已收口为邮箱单用户精确查询，并返回认证专用 `UserCredentialSnapshot`；密码哈希不再经过通用 `UserVo` 或任何用户查询响应。
  - `User` 登录查询以规范化邮箱为准；旧 SQLite 库若缺少身份字段、公开索引或相关索引，仍可通过 `DbMigrate apply/init/seed` 自动补齐当前结构。
  - 登录页提交后会立即禁用按钮并显示“登录中...”，避免重复点击把并发请求放大成新的等待。
  - `AccountController` 使用固定账户事件，`auth.account.login_result_prepared` 记录结果准备时的总耗时，省略邮箱、用户身份和分段明细；IdleSession 拒绝后记录固定事件。`SqlSugarAop` 使用 `database.slow` 记录慢连接 / 查询 / 命令，数据库失败由最终消费边界记录，边界见[日志敏感数据保护](./logging-sensitive-data.md)。
- 建议的排障顺序：
  - 先看 `Logs/Radish.Auth/Log.txt` 中的 `auth.account.*` 事件，以受控 `authReason / failureKind` 与登录结果总耗时定位大致边界（注册失败另有 `authStage`）；不能从总耗时推断用户查询、密码校验或角色查询各自耗时，也不能把结果准备视为 HTTP 响应完成。
  - 再看 `Logs/Radish.Auth/AopSql/AopSql.txt` 中的 `database.slow`，通过受控操作类型和耗时区分慢连接 / 查询 / 命令；候选链的查询方式见[日志系统](./logging.md)。
  - 若本地或测试环境仍使用旧 SQLite 库，先执行一次 `DbMigrate apply`，确认登录索引已自愈补齐后再复测。
  - 若问题只在标签页长时间后台恢复后出现，应同时复核当前 token 身份缓存、自动续期结果和前端恢复逻辑，不要把 Dock 的本地显示状态直接当作真实会话状态。
- 当前手工回归重点：
  - 标签页长时间后台后恢复，再触发受保护接口访问。
  - 登录按钮连点、网络抖动、旧 SQLite 库三类场景。
  - 切账号 / 切租户后重新登录，确认不会复用旧身份。

## 13. 迁移指南

当前主线已经收敛到 OIDC。旧 JWT 客户端迁移时保留 User / Role / UserRole 业务模型，把 Claims 来源切换到 OpenIddict principal，前端改由 OIDC 库管理 token；`/api/Login/GetJwtToken` 只作为历史兼容入口，不再用于新客户端。

OpenIddict 数据库的 provider 选择、migration 生成、验证与部署入口见 [OpenIddict 数据库与迁移](/guide/authentication-openiddict-database)。

## 14. 数据库配置

OpenIddict 本地默认使用 SQLite，测试 / 生产使用 PostgreSQL；`AuthOpenIddictDbContext` 是模型真相源，SQLite / PostgreSQL 分别维护 migration assembly。结构只由 `Radish.DbMigrate apply` 写入，Auth / API 启动不得自动迁移。

完整配置、设计时命令、空库 / schema adoption / 模型一致性门禁见 [OpenIddict 数据库与迁移](/guide/authentication-openiddict-database)。业务库的 ledger 规则见 [数据库结构变更协作口径](/guide/database-schema-change-governance)。

## 15. Scalar API 文档集成

### 15.1 OIDC 认证配置

页面、OpenAPI 文档及 Auth 登记使用同一个公开 Gateway。授权码使用 PKCE S256。[Scalar OAuth 配置](#scalar-oauth)

### 15.2 使用方式

1. 通过当前公开 Gateway 打开 `/scalar/v1`
2. 点击右上角 **Authenticate** 按钮
3. 选择 **oauth2** 认证方式
4. 点击 **Authorize** 按钮
5. 使用当前环境有效账号登录；仅当本地或受控测试环境显式开启开发默认用户种子时，才可使用开发演示账号 `admin@radishx.com` 或 `test@radishx.com`，通过邮箱和对应种子密码登录
6. 回到 Scalar 后，发送受保护账号接口 `GetUserByHttpContext` 请求，确认返回当前账号

### 15.3 客户端配置

回调、授权类型和作用域以 [Auth 的 Scalar 登记](https://github.com/RadishIntelligence/Radish/blob/dev/src/Radish.Auth/OpenIddict/OpenIddictSeedHostedService.cs)为准。公开回调由 [OidcPublicEndpoints](https://github.com/RadishIntelligence/Radish/blob/dev/src/Radish.Common/HttpContextTool/OidcPublicEndpoints.cs) 生成。

## 16. 扩展规划

- **第三方登录**：GitHub、微信、钉钉等 OAuth Provider
- **MFA**：TOTP、短信验证码
- **设备管理**：记住设备、异常登录检测
- [第三方 API Key](../features/open-platform.md#第三方-api-key-试点)已完成公开 Wiki 目录隔离试点，正式配置默认关闭，与 OIDC 客户端分别管理。
