# Gateway 标准 OIDC 发现与 JWKS 本机 HTTPS 验收 · 2026-12-17

**通过。** `dev` 的 `01d24b1c` 为标准发现和签名公钥集增加了[两条精确 GET 路由](../guide/gateway.md#oidc-discovery)。两套隔离实例分别通过 HTTPS 返回了本站元数据及签名公钥。停止 A 站 Auth 后，A 站两个入口均返回 502，B 站继续返回本站数据。重启复验结果一致。

## 环境与隔离

- macOS 27.3 arm64，.NET SDK 10.0.300。两站复制相同的 Debug 构建和提交中的配置，宿主使用 `Production` 环境。仅绑定本机回环地址。默认 5000 端口已有占用，未变更占用进程。
- 两站各自使用独立的临时根目录、SQLite、日志、Data Protection 目录以及 TLS、签名和加密证书。仅验收进程信任对应站点的临时 CA，验证主机名和服务端证书，实际协商 TLS 1.2。未修改系统信任或读取本地覆盖配置。
- 每站在空目录执行 `dotnet Radish.DbMigrate.dll doctor`、`apply`、`verify`。首次检查提示数据库尚未建立，初始化后两站严格检查均通过，各有 5 个 SQLite 文件。关闭 Redis、开发账号和原生实例发现。
- 每站依次启动 `dotnet Radish.Auth.dll` 与 `dotnet Radish.Gateway.dll`。该站的 `RADISH_PUBLIC_URL`、`GatewayService:PublicUrl` 和 `OpenIddict:Server:Issuer` 使用相同 HTTPS 根地址，`authCluster` 指向本站 Auth。未启动 API、前端或浏览器。

## 发现与公钥

按[验收步骤](../guide/authentication.md#oidc-gateway-check)匿名请求 `GET /.well-known/openid-configuration`。先核对公开源，再按响应的完整 `jwks_uri` 发起 GET。两次响应均为 200、`application/json`，无重定向或 `Set-Cookie`。

| 实例 | Auth 回环端口 | 实际 `issuer` | 实际 `jwks_uri` |
| --- | --- | --- | --- |
| A | 18520 | `https://localhost:18500/` | `https://localhost:18500/.well-known/jwks` |
| B | 19520 | `https://localhost:19500/` | `https://localhost:19500/.well-known/jwks` |

授权、换码、退出、用户信息、内省和撤销地址均为本站 HTTPS 地址。用相同的公开主机和协议作为转发上下文直连本站 Auth，发现文档与 JWKS 的 JSON 内容均与 Gateway 一致。

| 实例 | 临时签名证书对应的 `kid` | 公钥核对 |
| --- | --- | --- |
| A | `3A3FA0696C53C7BA7F24ACFC55723A19B1E77FFE` | RSA 模数、指数及证书一致 |
| B | `FAB252D3E2A4694DFEC5DB1F3667B7EEDAB8F52C` | RSA 模数、指数及证书一致 |

两站的 `kid` 不同，均标记为签名用途，未返回私钥参数。按 A → B → A 顺序复查，A 的签名公钥保持不变。停止 A 站 Auth 后再次请求 A 的两条路径，均返回 502，未返回前端首页。随即复查 B 的发现文档与公钥，仍与 B 站 Auth 一致。

## 错误响应与复验

两站分别执行以下 17 项检查，全部通过。

| 请求变化 | 覆盖数（每站） | 结果 |
| --- | ---: | --- |
| 两条路径分别使用 HEAD、POST、OPTIONS | 6 | 405，`Allow: GET` |
| 两条路径分别追加斜杠、改为大写 | 4 | 404 |
| 两条路径分别使用另一站的 Host、另一站的转发主机、HTTP 转发协议 | 6 | 400 |
| 请求未启用的 `/connect/radish-instance` | 1 | 404，标准发现仍可用 |

首次在沙盒中启动 Auth 时未在 35 秒内监听，已停止该进程。宿主机两轮运行均通过。第一轮临时密钥目录初始化时提示 Data Protection 缺少 XML 加密器。复验沿用同一批临时密钥，仅通过 Kestrel 端点配置监听地址，移除重复的 URL 环境变量后启动警告消失。两站的 `kid` 与第一轮一致，复验中仅主动停止 A 站 Auth 时产生两次预期的转发失败警告。

## 清理与边界

四个宿主均已正常退出，四个端口无监听。退出后每站有 3 条 OpenIddict 客户端登记，业务用户与 OpenIddict 令牌均为 0。已删除本轮专用目录及其中的数据库、证书、临时密钥、日志和验收脚本，并复核目录不存在。

本轮只验证本机 Kestrel HTTPS 到 Auth 的匿名元数据链路。未进行真实登录、换码、令牌验签或密钥轮换，未覆盖外层反向代理、官方服务或生产部署。[原生双实例登录与切站](./f4-flutter-native-macos-dual-instance-runtime-2026-12-12.md)沿用原有验收范围。
