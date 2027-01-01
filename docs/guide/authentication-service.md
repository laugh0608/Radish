# 认证服务统一指南

## 概述

Radish 使用 OIDC 认证，Web 通过 `auth.ts` 管理登录与退出，通过 `tokenService` 恢复会话并获取短令牌。普通 Web 支持由 Auth 保管凭据的同源会话，部署默认关闭。旧 Web、Console 与 Flutter 沿用各自登录入口。[普通 Web 会话专题](../features/auth-session-overnight-recovery-plan.md#web-session-repair)

当前统一访问口径如下：

- 开发运行：前端开发服务器通过 `VITE_*` 指向 `https://localhost:5000`
- 测试部署：前端优先读取 `/runtime-config.js`，默认回落到 `RADISH_PUBLIC_URL=https://IP:port`
- 生产部署：前端优先读取 `/runtime-config.js`，默认回落到 `RADISH_PUBLIC_URL=https://radish.example.com`
- 除本地联调外，不再推荐前端直连 `http://localhost:5200` 或单独暴露 `https://auth.xxx` / `https://api.xxx` 两套公网入口

## 注册与登录凭证

- B6 后注册页不再收集 `Username / LoginName`；登录凭证固定为 `Email + Password`。
- 注册必填 `Email`、`DisplayName`、密码与确认密码。
- `Email` 必填，按邮箱格式校验，长度不超过 `254`，提交后统一转为小写保存；同一邮箱只能绑定一个有效用户。
- `DisplayName` 必填，长度由 `UserIdentity.DisplayName.MinLength` / `UserIdentity.DisplayName.MaxLength` 系统设置治理；当前只允许中文、英文字母和数字。
- 注册页必须提示 `DisplayName` 会公开展示在个人主页、帖子、评论、聊天、榜单和艾特搜索中，后续修改受次数、冷却时间和滚动窗口限制。
- 登录框只接收邮箱和密码，服务端按规范化邮箱匹配可登录用户，并保持统一的失败提示。
- `User.UserName` 数据库列当前仍承接公开展示名语义；公开页面应展示 `DisplayName#PublicIndex` 或等价 `DisplayHandle`，不得把 `LoginName` 或 `Email` 当作公开昵称。
- `LoginName` 已从当前实体、注册 / 登录链路、Bootstrap、普通 DTO、Console 系统设置和新库 schema 退场；旧本地 SQLite 不做兼容迁移，按 B6 要求删除并重新初始化。
- 创建用户时由服务端分配 `User.PublicId` 与 `User.PublicIndex`，前端不计算公开索引，也不把公开索引用作登录凭证。
- `PublicIndex` 自动分配会读取 `UserIdentity.PublicIndex.ReservedIndexes` 与 `UserIdentity.PublicIndex.VanityRules`，跳过显式保留号和命中靓号规则的号码；配置 JSON 非法、越界、重复或包含未知规则键时，后端应暴露配置错误。

## 认证架构

### 认证流程

```text
前端应用 (Client / Console)
    ↓  统一访问公开入口
Radish.Gateway
    ├─ /Account/**、/connect/**、/web/session/** → Radish.Auth
    ├─ GET /.well-known/openid-configuration     → Radish.Auth
    ├─ GET /.well-known/jwks                     → Radish.Auth
    └─ /api/**、/hub/**                           → Radish.Api
```

- 普通 Web 在同源 HTTPS Gateway 下读取 `/web/session/status` 选择登录模式。`cookie` 模式使用 `radish-web`，Auth 接收 `/web/session/callback` 并完成授权码兑换。浏览器重开后通过 Cookie 恢复，新的短 bearer 只驻留内存。
- 明确返回 `legacy` 时，旧 Web 继续走 `/oidc/callback` 与 `/connect/token`。网络故障或缺少会话模式的响应进入待恢复状态。Console 和 Flutter 继续使用各自原有入口。
- [标准 OIDC 发现](./gateway.md#oidc-discovery)由 OpenIddict 提供，客户端可从文档的 `jwks_uri` 读取签名公钥。现有 Web、Console 和 Flutter 保留固定登录路径。
- Native 的 [`GET /connect/radish-instance`](../frontend/client-server-connection-plan.md#discovery) 用于登录前确认实例与协议兼容性。该匿名只读入口默认关闭，复用 Gateway 的 Auth 路由，不发放凭据。它的开关不影响标准发现。
- [Android](../frontend/client-server-connection-plan.md#android-auth-binding) 与 [macOS](../frontend/client-server-connection-plan.md#auth-binding) 在登录、回调、恢复和刷新前复验原站。登录成功和错误回调均要求唯一且匹配的 `state` 和 `iss`。原生前台通知只提示有回调待取，Flutter 统一读取和校验。两端旧版用户均需重新登录。
- [切换服务器](../frontend/client-server-connection-plan.md#android-runtime-switch)须先退出。确认后重新核对目标，清理并回读待登录记录与暂停会话，保存并回读活动站点，再装配新客户端。[钥匙串等待与跳过](../features/flutter-native-product-ui-design.md#macos-session-recovery)限于 macOS。iOS 仍使用构建站点。

### 核心组件

- **Radish.Auth**: OIDC 认证服务器 (基于 OpenIddict)
- **Radish.Gateway** 提供统一公网入口及同源 Cookie 转发边界。[Gateway 路由](./gateway.md)
- **frontend/radish.client/src/services/auth.ts**: 前端认证服务
- **@radish/http**: HTTP 客户端，自动添加 Token

## 认证服务 API

### 文件位置

```
frontend/radish.client/src/services/auth.ts
```

### 导出方法

#### redirectToLogin()

**用途**: 跳转到 OIDC 登录页面

**方法签名**:
```typescript
function redirectToLogin(options?: { returnPath?: string | null }): void
```

**使用场景**:
- 用户点击登录按钮
- 检测到未登录状态
- Token 过期需要重新登录
- 登录后需要回到特定正式 Web 交易上下文，例如公开商品页进入 `/shop/product/:productId?intent=purchase` 后继续购买，或进入 `/shop/order/:orderId` 查看订单
- 登录后需要回到特定 Web 参与现场，例如 `/circle` 我的圈子，公开帖子详情的轻回应 / 根评论输入区，或论坛作者态 `/forum/compose`、`intent=answer|edit|history`
- 登录后需要回到纯 Web 私域入口，例如 `/notifications`、`/me`、`/me/content`、`/me/history`、`/me/attachments`、`/me/experience`、`/messages` 或 `/pet`

**示例**:
```typescript
import { redirectToLogin } from '@/services/auth';

// 登录按钮点击事件
const handleLogin = () => {
  redirectToLogin();
};
```

需要保留登录后上下文时，只允许传入经过约束的返回路径：

```typescript
import { redirectToLogin } from '@/services/auth';

redirectToLogin({
  returnPath: '/shop/product/123?intent=purchase'
});

redirectToLogin({
  returnPath: '/circle?tab=following'
});

redirectToLogin({
  returnPath: '/forum/post/pst_018f6b6f7c7d70008f8f8f8f8f8f8f8f?intent=comment'
});

redirectToLogin({
  returnPath: '/forum/compose'
});

redirectToLogin({
  returnPath: '/pet'
});
```

同源会话模式向 `/web/session/login` 提交经过约束的返回路径，按 Auth 返回的同源授权地址跳转。以下步骤适用于旧 Web 模式。

1. 由 `@radish/http` 使用 Web Crypto 生成密码学随机 `state` 与 `code_verifier`，派生 PKCE S256 `code_challenge`
2. 将本次授权尝试按 client id 写入 sessionStorage，绑定回调 URI 与五分钟有效期
3. 构建 OIDC 授权 URL (`/connect/authorize`)；如传入 `returnPath`，另外写入一次性认证返回路径
4. 设置参数:
   - `client_id`: radish-client
   - `response_type`: code
   - `redirect_uri`: {origin}/oidc/callback
   - `scope`: openid profile offline_access radish-api
   - `state`: 本次随机状态
   - `code_challenge`: 本次 verifier 的 SHA-256 摘要
   - `code_challenge_method`: S256
   - `culture`: 当前语言设置
5. 跳转到认证服务器；调用方不能通过附加参数覆盖 client、redirect、scope、state 或 PKCE 参数

认证返回路径约束：

- 只接受同源相对路径，不接受绝对 URL、`//` 开头路径或包含反斜杠的路径
- 当前只允许以下白名单路径，避免登录回调被外部开放重定向利用：
  - `/desktop`：用于工作台上下文，例如 shop 购买、订单 / 背包入口或 forum 工作台定位
  - `/circle`：用于“我的圈子”登录回流，仅保留 `tab=feed|following|followers` 和正整数 `page`
  - `/notifications`：用于通知中心登录回流，不接受 query 或 hash
  - `/me`、`/me/assets`、`/me/assets/transactions`：用于我的状态、资产和资产流水登录回流，不接受 query 或 hash
  - `/me/content`：用于我的内容登录回流，仅保留 `tab=posts|comments|quick-replies` 和正整数 `page`
  - `/me/history`、`/me/experience`：用于最近访问和经验记录登录回流，仅保留正整数 `page`
  - `/me/attachments`：用于附件库登录回流，仅保留 `businessType=All|General|Post|Comment|Avatar|Document`、`keyword` 和正整数 `page`
  - `/messages`：用于消息复访登录回流，可保留合法 `channelId/messageId`，其中存在 `messageId` 时必须同时存在合法 `channelId`
  - `/pet`：用于电子宠物登录回流，不接受 query 或 hash
  - `/forum/compose`：用于作者发帖回流，可保留正整数 `category`
  - `/forum/post/:postId`：仅用于公开详情参与回流，`postId` 必须是 `pst_...` PublicId 或正整数旧 ID，且必须携带 `intent=comment|quickReply|answer|edit|history`；可选 `commentId` 必须是正整数，且只允许搭配 `comment|quickReply`
  - `/shop/product/:productId`：仅用于商品购买回流，必须携带 `intent=purchase`
  - `/shop/orders`、`/shop/inventory`、`/shop/order/:orderId`：用于订单、背包和订单详情登录回流，不接受额外 query
  - `/docs/mine`、`/docs/compose`、`/docs/edit/:documentId`、`/docs/revisions/:documentId`：用于文档作者工作流登录回流，不接受 query 或 hash
- 普通公开阅读来源、专题返回和分享复制不应进入认证返回路径；公开详情 canonical、OpenGraph、JSON-LD、sitemap 和复制链接不携带 `intent`、`commentId` 或来源状态
- 换码超时后保留合法返回路径，重新授权成功后一次性消费。

#### logout()

**用途**是执行用户主动退出。同源会话先调用 `/web/session/logout` 撤销当前会话，成功后继续 OIDC 登出。自动到期只清理当前应用会话。

**方法签名**:
```typescript
function logout(): void
```

**使用场景**:
- 用户点击登出按钮
- 安全退出

**示例**:
```typescript
import { logout } from '@/services/auth';

// 登出按钮点击事件
const handleLogout = () => {
  logout();
};
```

旧 Web 模式按以下流程退出。已迁移资料中的 WebOS 使用下文所述的专用键前缀。

1. 清除本地存储:
   - `radish_client_access_token`
   - `radish_client_refresh_token`
   - `radish_client_token_expires_at`
   - `radish_client_token_refresh_at`
   - `cached_user_info`（与当前 access token 身份强绑定的一次性当前用户引导缓存）
2. 构建 OIDC 登出 URL (`/connect/endsession`)
3. 设置参数:
   - `post_logout_redirect_uri`: {origin}
   - `client_id`: radish-client
   - `culture`: 当前语言设置
4. 跳转到认证服务器

#### hasAccessToken()

**用途**: 检查是否有有效的客户端访问令牌

**方法签名**:
```typescript
function hasAccessToken(): boolean
```

**使用场景**:
- 判断用户是否已登录
- 决定是否显示登录/登出按钮
- 决定是否建立 WebSocket 连接

**示例**:
```typescript
import { hasAccessToken } from '@/services/auth';

// 检查登录状态
if (hasAccessToken()) {
  console.log('用户已登录');
  // 显示用户信息
} else {
  console.log('用户未登录');
  // 显示登录按钮
}
```

**注意事项**:
- 此方法仅检查 Token 是否存在，不验证 Token 是否有效
- 如果需要验证 Token 有效性，应调用 API 接口

## 使用示例

### 1. 登录/登出按钮

```typescript
import { useState, useEffect } from 'react';
import { redirectToLogin, logout, hasAccessToken } from '@/services/auth';
import { Button } from '@radish/ui';

export const AuthButton: React.FC = () => {
  const [isLoggedIn, setIsLoggedIn] = useState(false);

  useEffect(() => {
    setIsLoggedIn(hasAccessToken());
  }, []);

  const handleLogin = () => {
    redirectToLogin();
  };

  const handleLogout = () => {
    logout();
  };

  return (
    <div>
      {isLoggedIn ? (
        <Button onClick={handleLogout}>登出</Button>
      ) : (
        <Button onClick={handleLogin}>登录</Button>
      )}
    </div>
  );
};
```

### 2. 路由守卫

```typescript
import { useEffect } from 'react';
import { useNavigate } from 'react-router-dom';
import { hasAccessToken, redirectToLogin } from '@/services/auth';

export const ProtectedRoute: React.FC<{ children: React.ReactNode }> = ({ children }) => {
  const navigate = useNavigate();

  useEffect(() => {
    if (!hasAccessToken()) {
      // 未登录，跳转到登录页
      redirectToLogin();
    }
  }, [navigate]);

  if (!hasAccessToken()) {
    return <div>正在跳转到登录页...</div>;
  }

  return <>{children}</>;
};
```

### 3. API 请求集成

```typescript
import { apiGet } from '@radish/http';
import { hasAccessToken, redirectToLogin } from '@/services/auth';

export async function getUserProfile() {
  // 检查是否已登录
  if (!hasAccessToken()) {
    redirectToLogin();
    return null;
  }

  // 发送 API 请求（自动添加 Token）
  const response = await apiGet<UserProfile>('/api/v1/User/GetProfile', {
    withAuth: true,
  });

  if (!response.ok) {
    // Token 可能已过期
    if (response.statusCode === 401) {
      redirectToLogin();
    }
    return null;
  }

  return response.data;
}
```

### 4. WebSocket 认证集成

三个 Hub 由 `hubSession.ts` 统一选择路由和 bearer 提供者。同源 Web 使用 `/hub/web/{notification,chat,comment}`，认证到期后获取新令牌并恢复订阅。旧客户端继续使用 `/hub/{notification,chat,comment}`，游客评论维持匿名连接。页面接入现有三个 Hub 服务即可。[路由与重连实现](../../frontend/radish.client/src/services/hubSession.ts) · [Gateway 排障](./gateway.md#q7-signalr-websocket-连接失败)

### 5. 自动刷新 Token

同源 Web 的启动恢复、认证 API 和 Hub 共用 `tokenService`。浏览器通过 `/web/session/token` 获取短 bearer，Auth 在服务端轮换凭据。旧 Web 通过 `configureTokenRefresh` 调用 `/connect/token`。Console 在请求前续期。读写请求的 401 恢复规则见 [共享 HTTP 客户端](../frontend/http-client.md#7-401-与-token-刷新)。

## Token 管理最佳实践

### 1. Token 存储

同源模式下浏览器只在内存保留短 access token 和会话防伪值。下列 `tokenService` 存储操作仅用于旧 Web 认证接线。

```typescript
import { tokenService } from '@/services/tokenService';

// 存储 Token
tokenService.setTokenInfo({
  access_token: token,
  refresh_token: refreshToken,
  expires_in: expiresIn,
  token_type: 'Bearer',
});

// 读取 Token
const token = tokenService.getAccessToken();

// 清除 Token
tokenService.clearTokens();
```

**注意事项**:
- 普通 Web 首次成功取得 Cookie 会话短令牌时清理旧共享键并写入迁移标记。此后新打开的 `/desktop` 和返回该入口的 `/oidc/callback` 将令牌、有效期、活动时间及用户缓存写在 `radish:webos:` 前缀下。回调按当前标签保存的合法站内返回路径选键，同一文档沿用已选位置。[存储选择](../../frontend/radish.client/src/services/legacyAuthStorage.ts)
- 不要在 URL 参数中传递 Token
- 不要在 console.log 中输出 Token
- `cached_user_info` 只用于登录态 bootstrap 阶段的短暂用户资料复用，缓存内容必须与当前 access token 的 `userId + tenantId + token 会话` 绑定，并在消费后立即清除；不能把它当作跨账号、跨租户的长期资料缓存

### 2. Token 验证

```typescript
import { apiGet } from '@radish/http';
import { tokenService } from '@/services/tokenService';
import { redirectToLogin } from '@/services/auth';

// 验证 Token 是否有效
export async function validateToken(): Promise<boolean> {
  const response = await apiGet('/api/v1/User/GetProfile', {
    withAuth: true,
  });

  if (!response.ok) {
    if (response.statusCode === 401) {
      // Token 无效，清除并重新登录
      tokenService.clearTokens();
      redirectToLogin();
    }
    return false;
  }

  return true;
}
```

### 3. Token 过期处理

在 HTTP 客户端配置中统一处理 401 错误：

```typescript
import { configureApiClient } from '@radish/http';
import { getApiBaseUrl } from '@/config/env';
import { tokenService } from '@/services/tokenService';
import { redirectToLogin } from '@/services/auth';

configureApiClient({
  baseUrl: getApiBaseUrl(),
  onError: (error) => {
    // 检查是否是 401 错误
    if (error.message.includes('401')) {
      // 清除 Token
      tokenService.clearTokens();
      // 跳转到登录页
      redirectToLogin();
    }
  },
});
```

### 4. 多标签页同步

普通 Web 在支持 `BroadcastChannel` 的浏览器中通过 `radish-web-session` 广播 `signed-out`。其他普通 Web 标签收到后清理内存凭据。不支持广播时，页面在下次向 Auth 查询或取令牌时确认会话状态。历史入口按自己的旧协议处理退出。[广播与入口选择](../../frontend/radish.client/src/services/browserWebSession.ts) · [同一资料两入口复验](../records/auth-session-open-page-upgrade-2026-11-28.md#两入口交替刷新的浏览器复验)

## OIDC 回调处理

### 回调路由

`radish-client` 的旧 Web 与 WebOS 回调由 `OidcCallbackPage.tsx` 处理。普通 Web 的 `radish-web` 回调在 Auth 的 `/web/session/callback` 完成。

当前实现要点：

- Web 与 Console 在当前源分别使用 `/oidc/callback` 与 `/console/callback`。
- 两端共用 `@radish/http` 的授权与回调处理。授权尝试按 client id 保存随机 `state`、`code_verifier`、redirect URI 和开始时间，五分钟后失效。
- callback 先从地址栏移除 code、state、issuer、session 与授权错误参数，再一次性消费对应授权尝试；state 缺失 / 失配、尝试缺失 / 过期和重复消费均失败关闭
- 回调页调用 `redeemOidcAuthorizationCode()` 并提交同次 `code_verifier` 完成[换码](#oidc-exchange-timeout)。React Strict Mode 重复执行同一回调时复用在途请求及其剩余时间。
- 授权取消、Token 网络 / 非 2xx / 无效响应使用稳定的本地化错误；原始 `error_description` 与 Token 响应正文不直接展示
- 两端通过 `tokenService` 保存令牌。Web 调用 `hydrateAuthUser()` 预热头像、昵称和等级等资料。Console 通知应用令牌已更新。
- `cached_user_info` 仅用于与当前访问令牌身份绑定的一次性引导，消费后清理，禁止跨账号或租户复用。
- 成功后优先消费一次性认证返回路径。Web 无有效来源时通过 `window.location.replace('/')` 回到根入口。
- 普通浏览器根入口 `/` 会进入 `/discover` Web 公开分发页；暂时弃用的 Tauri 历史资产仍保留进入 `/desktop` 的兼容行为
- 当前认证返回路径使用严格白名单：`/desktop` 用于工作台上下文，`/circle` 用于我的圈子登录回流，`/notifications`、`/me`、`/messages` 和 `/pet` 用于纯 Web 登录态私域复访，`/forum/post/:postId?intent=comment|quickReply` 用于公开详情轻参与回流
- Console 只恢复同一 Console base 内的安全来源，拒绝外部地址、登录 / callback 循环、反斜杠、控制字符及 query / fragment 中的凭据参数，并按当前标签页一次性消费

回调页只负责协议闭环和用户资料预热，不承载登录测试 UI、天气示例或其他 demo 行为。

<a id="oidc-exchange-timeout"></a>

### Web 与 Console 换码超时恢复

[共享换码请求](../../frontend/radish.http/src/oidc-callback.ts)从发起 `POST /connect/token` 到读完成功或错误正文共用 **15 秒**。收到响应头或部分正文不会重新计时。此时限不包含用户在浏览器中登录、同意授权或换码成功后的资料加载。普通 Web 的同源会话开关仍默认关闭。

超时后中止请求，清除本次换码记录，使用 `token_request_failed` 和本地化超时提示。服务端可能已经消费授权码。用户选择“重新登录”后重新发起授权，使用新的 `state`、PKCE 参数和授权码。保留合法来源，成功后只消费一次。旧响应不能写入令牌、跳转或清除新尝试。

[自动化测试](../../frontend/radish.http/tests/oidcFlow.test.ts) · [桌面与移动视口联验记录](../records/web-console-oidc-timeout-2027-01-01.md)

### 入口分流

`frontend/radish.client/src/main.tsx` 会先识别 `/oidc/callback` 并加载独立回调页；公开内容路径进入 `PublicEntry`；`/workbench` 进入正式 Web 功能地图；`/desktop` 进入 WebOS 历史入口。历史 `/?demo` 不再有特殊分流。

## 环境配置

### 运行时优先级

部署态前端认证地址优先级如下：

1. `/runtime-config.js`
2. `VITE_AUTH_BASE_URL` / `VITE_API_BASE_URL`
3. 默认回退值 `https://localhost:5000`

因此，测试部署与生产部署通常不需要把前端写死到独立的 Auth/API 域名；大多数情况下，统一使用 Gateway 公开入口即可。

### 环境变量

```env
# .env.development
VITE_AUTH_BASE_URL=https://localhost:5000
VITE_API_BASE_URL=https://localhost:5000

# Deploy/.env for test
RADISH_PUBLIC_URL=https://test.radish.example.com
RADISH_IMAGE_TAG=v26.3.2-test
# 可选：若不填，frontend 容器会回退到 RADISH_PUBLIC_URL
# VITE_AUTH_BASE_URL=https://test.radish.example.com
# VITE_API_BASE_URL=https://test.radish.example.com

# Deploy/.env for release
RADISH_PUBLIC_URL=https://radish.example.com
RADISH_IMAGE_TAG=v26.3.2-release
# 可选：若不填，frontend 容器会回退到 RADISH_PUBLIC_URL
# VITE_AUTH_BASE_URL=https://radish.example.com
# VITE_API_BASE_URL=https://radish.example.com
```

### 配置读取

```typescript
// src/config/env.ts
const defaultPublicUrl = 'https://localhost:5000';

export function getAuthBaseUrl(): string {
  const authBaseUrl =
    window.__RADISH_RUNTIME_CONFIG__?.authBaseUrl ||
    import.meta.env.VITE_AUTH_BASE_URL ||
    defaultPublicUrl;

  if (window.location.port === '5000') {
    return window.location.origin;
  }

  return authBaseUrl.replace(/\/$/, '');
}

export function getApiBaseUrl(): string {
  const apiBaseUrl =
    window.__RADISH_RUNTIME_CONFIG__?.apiBaseUrl ||
    import.meta.env.VITE_API_BASE_URL ||
    defaultPublicUrl;

  if (window.location.port === '5000') {
    return window.location.origin;
  }

  return apiBaseUrl.replace(/\/$/, '');
}
```

补充约束：

- 当前推荐让 `VITE_AUTH_BASE_URL` 与 `VITE_API_BASE_URL` 在部署态都指向同一个 Gateway 公开入口。
- 如果未来确实拆成独立 `auth.example.com` / `api.example.com`，必须同时复核 Gateway 转发、OIDC Issuer、客户端回调地址与 CORS，不能只改前端环境变量。

## 常见问题

### Q: 为什么要统一认证服务？

A: 统一认证服务的好处：
- **避免代码重复**：登录/登出逻辑只需维护一处
- **统一行为**：所有组件使用相同的认证流程
- **易于维护**：修改认证逻辑只需更新一个文件
- **类型安全**：TypeScript 类型定义确保正确使用

### Q: 如何处理 Token 过期？

调用统一认证服务恢复。当同源会话明确失效时清理本地状态并保留安全的登录回流路径。临时断网或服务错误保留会话待恢复。受保护页面等恢复结果再决定跳转。

### Q: 多个前端应用如何避免登录态互相污染？

普通 Web 使用独立 `radish-web` 服务端会话，旧 Web 与 Console 分别使用 `radish_client_*`、`radish_console_*` 存储键。跨应用导航只传递受控路径。[Client 与 Console 导航](../frontend/client-console-navigation-contract.md)

### Q: 同源会话能保留多久？

Auth 执行 7 天不活跃窗口和 30 天绝对上限。浏览器可在期限内关页后恢复。旧普通 Web 会话切换到同源模式时需要交互认证一次。[会话期限与迁移](../features/auth-session-overnight-recovery-plan.md#web-session-repair)

## 安全建议

### 1. HTTPS 入口约束

生产环境必须通过外部 HTTPS 入口访问 Gateway，例如 `https://radish.example.com`。

补充说明：

- 测试部署也建议直接使用 `https://IP:port`，即使浏览器对自签名证书弹出告警也是预期行为。
- 不要在前端代码里硬编码把 `http:` 替换成 `https:`；协议、域名与端口应由 `RADISH_PUBLIC_URL` 和运行时配置统一决定。
- 如果生产环境仍以 `http://` 访问公开入口，通常意味着外部反代或域名配置有误，而不是前端认证逻辑问题。

### 2. Token 不要暴露

```typescript
// ❌ 错误：在 URL 中传递 Token
window.location.href = `/profile?token=${token}`;

// ✅ 正确：使用 HTTP Header
const response = await apiGet('/api/v1/User/GetProfile', {
  withAuth: true,
});
```

### 3. 清理敏感数据

登出时清理所有敏感数据：
```typescript
import { tokenService } from '@/services/tokenService';

export function logout(): void {
  // 清理 Token 与缓存
  tokenService.clearTokens();

  // 清理其他敏感数据
  sessionStorage.clear();

  // 跳转到登出端点
  // ...
}
```

### 4. XSS 防护

不要使用 `dangerouslySetInnerHTML` 渲染用户输入：
```typescript
// ❌ 错误：可能导致 XSS
<div dangerouslySetInnerHTML={{ __html: userInput }} />

// ✅ 正确：React 自动转义
<div>{userInput}</div>
```

## 相关文档

- [@radish/http 包文档](../frontend/http-client.md)
- [前端设计](../frontend/design.md)
- [Gateway 配置指南](./gateway.md)
- [OIDC 规范](https://openid.net/specs/openid-connect-core-1_0.html)
