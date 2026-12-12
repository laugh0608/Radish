# 官方客户端、官方端点与自部署实例连接规划

2026-12-12 恢复 macOS Native 连接专题。[匿名实例发现](#discovery)与[游客选择服务器](#selection)已通过离线测试。macOS 游客可以验证、保存和复验一个自部署地址。登录和业务请求仍使用当前构建配置，认证隔离和实例切换待接入。

确认日期：2026-10-12（Asia/Shanghai）。

本文面向产品、Flutter、Web、认证与发布维护者，定义同一官方客户端连接不同 Radish 实例的产品要求、实施拆分与验收范围。[发现协议](#discovery)供 Auth 与 Flutter 共同使用。[切换与数据归属](#isolation)约束后续接入，官方服务开放与平台发行单独验收。

## 已确认的产品方向

同一平台、同一正式发布渠道的同一个官方客户端安装包，必须支持连接官方端点和用户自部署的兼容 Radish 后端。用户在客户端运行时选择“官方服务”或“自部署服务器”，填写并保存实例入口即可，无需修改源码、重新编译、重签名或下载实例专用安装包。

官方端点是正式产品交付目标；真实域名、开放时间、运营资源与服务范围在发布专题中确认。服务尚未开放时应说明状态并允许配置自部署入口，不能把示例域名当作官方服务，也不能静默连接其他实例。自部署实例的核心社区路径不以官方端点在线为前提。

官方与自部署是部署归属选择，不是互相联通的社区。账户、内容、权限、资产和治理均归各自实例；连接选择不自动实现联邦、跨实例登录、数据迁移或内容合并。第三方重写后端的兼容支持需另行定义，本规划首先覆盖官方服务端的兼容自部署版本。

## 客户端与 Web 的分工

- Flutter Native 承担安装包内的运行时服务器选择。API、Auth、实时连接和公开链接由选定实例的已验证入口派生，沿用 Gateway 统一公开入口，不建立第二套业务后端。
- Web 支持同一官方前端构建产物在官方或自部署实例域名下运行，部署时以公开运行配置连接本实例，无需按域名重新编译；页面、登录和 API 沿用实例同源边界。
- 浏览器访问自部署实例的 Web 入口即可使用该实例。官方托管 Web 跨域携带认证请求连接任意后端不属于本次确认，不以新增 credentialed CORS 代替原生服务器选择。
- Console、WebOS 与 Tauri 不因本规划新增原生产品线或跨实例管理能力。既有 Web-first、Flutter 次级与平台阶段门槛继续有效。

## 连接与切换流程

1. 首次进入或未登录时展示当前服务归属、服务器选择与自部署地址输入；离开选择页前验证地址和兼容性。
2. 在发送登录凭据前，以不含凭据的有界请求确认实例身份、协议兼容性、可用能力与认证入口。发现信息不能任意改变目标 origin 或取得其他实例的 Token。
3. 按选定实例发起 OIDC；认证尝试绑定实例、回调和请求代次，完成后进入该实例的社区内容。界面持续可查看当前实例。
4. 切换前处理未保存编辑及未完成操作，终止旧实例的活动请求、实时连接与认证尝试；切换失败保留明确可恢复状态，不静默返回官方端点。
5. 新实例重新建立自己的会话。旧请求、冷启动回调、深链、最近阅读和通知只在所属实例消费；同名用户和相同对象 ID 不足以跨实例复用状态。

会话、安全存储键、缓存、最近入口和待处理动作必须按已验证实例及账户隔离。OIDC 账户继续依据 issuer 与 subject 识别，但相同身份提供方不授予另一实例的业务权限，也不允许重用不适用于目标实例的访问凭据。

切换不是迁移。原实例内容、钱包和权限不随地址变化搬走；迁移需独立确认。旧单实例本地状态升级时只能绑定其已知原实例，不能自动归给新选中的服务器。

<a id="discovery"></a>

## 首批契约与验收

[启动装配](../../Clients/radish.flutter/lib/app/bootstrap.dart)从 [AppEnvironment](../../Clients/radish.flutter/lib/core/config/app_environment.dart) 取编译期 Gateway，一次性创建会话、认证、请求客户端和业务仓库。首批独立验证候选服务器，不替换这些对象，不读取本地账户。Web 沿用实例同源部署，Radish.Api、数据库和 OIDC 客户端注册不变。

### 发现请求

[Flutter 发现客户端](../../Clients/radish.flutter/lib/core/network/native_instance_discovery.dart)只向用户指定的 HTTPS 根地址发送一次匿名 `GET /connect/radish-instance`。Gateway 用[现有路由](../../Radish.Gateway/appsettings.json)将 `/connect/**` 转交 Radish.Auth。[Auth 发现服务](../../Radish.Auth/OpenIddict/NativeInstanceDiscoveryService.cs)从部署配置读取实例标识，从 OpenIddict 的公开签发地址取得 issuer，不根据请求 Host、转发头或内部服务地址构造返回值。

- [Auth 配置](../guide/configuration.md#native-discovery)使用 `NativeConnection:InstanceId`。每个独立社区生成一次非零、带连字符的 UUID，备份时保存该标识。同一部署的副本、更新和原站恢复保持不变。独立克隆必须换号。该值公开返回，不得填写密钥或复用租户、机器、日志实例及客户端 ID。
- 入口采用 HTTPS、多段 ASCII DNS 名和 1–65535 端口。省略默认端口，主机转小写，允许一个根斜线。拒绝用户名密码、路径、查询、片段、IP、保留示例域和畸形端口。仅 development 另允许 `https://localhost` 及其显式端口，仍要求系统认可证书。局域网 IP、自签证书例外和路径前缀暂不支持。
- 独立 HTTP 请求不附带 Authorization、Cookie 或设备标识，不跟随重定向，不调用刷新逻辑。总时限 5 秒，响应体上限 8 KiB，按流累计。仅接受无压缩的 UTF-8 JSON，禁用缓存。失败时仅报告分类，不回显响应正文或用户输入。
- `404` 表示未开启或旧站点不支持，`503` 表示发现配置或服务暂不可用。证书不可信、超时、网络异常、重定向、非预期状态码、响应不合法、版本或能力不兼容、签发方不匹配均终止发现。失败不触发登录、保存、回退或清空当前选项。

### 200 响应

[Auth 接口](../../Radish.Auth/Controllers/NativeInstanceController.cs)返回独立的 `NativeInstanceVo`，使用宿主的 camelCase JSON。协议版本独立于产品版本和业务 API 版本。

| 字段 | v1 要求 |
| --- | --- |
| `voProduct` | 字符串 `radish` |
| `voInstanceId` | 小写带连字符的非零 UUID |
| `voIssuer` | 公开 HTTPS 根地址，必须与请求的规范 origin 加一个 `/` 逐字相同 |
| `voProtocolMin`、`voProtocolMax` | 正整数闭区间，当前服务端为 [1, 1]，客户端要求包含 1 |
| `voCapabilities` | 字符串数组，至少包含 `oidc-code-s256` 和 `authorization-response-iss`。未知能力与新增字段不参与选址 |

成功结果只包含校验后的实例标识、原始目标规范化得到的 Gateway 和确认过的 issuer。API、授权、换令牌、退出均沿用该 Gateway 下的固定路径。服务端不能指定另一个目标或要求放宽 TLS。发现表示协议兼容，不能证明登录可用、站点为官方或业务 API 健康。

### 首批验证

- [Auth 测试](../../Radish.Api.Tests/Auth/NativeInstanceDiscoveryTest.cs)用内存请求核对 GET 路由、匿名访问、禁用与配置错误、伪造 Host、缓存控制、响应类型和字段。校验 Gateway 的既有路径归属，并对照 OpenIddict 授权响应处理器实际生成的 `iss`。
- [Flutter 测试](../../Clients/radish.flutter/test/native_instance_discovery_test.dart)用受控传输核对规范化、TLS 失败、无凭据、超时、跨域和同域跳转、错误状态、响应上限、类型和能力校验。两端采用[同一成功样本](../../Clients/radish.flutter/test/fixtures/native_instance_v1.json)。
- 后续隔离联验再从真实 Gateway 反代入口确认两台服务器的证书、issuer、登录及恢复。首批不连接生产，不启动项目或模拟器。

<a id="selection"></a>

## 第二批 · macOS 游客选择服务器

**入口与权限。** 游客账户菜单的「服务器选择」只管理本机记录。游客从任意入口发起登录时，先显示同一面板，只有明确点击「在当前服务器登录」才可以记录登录回跳目标、生成授权尝试和打开浏览器。关闭面板、验证、保存均不触发登录。已登录用户、Android、iOS 与其他平台保持原流程。

**面板结构。** 继承主题选择器的窗口分级、语义色和焦点规则。compact 用可滚动底部面板，medium / expanded 用限宽对话框。标题和关闭按钮下先显示当前实际使用的地址，登录确认按钮只属于该区域。官方服务显示「暂未开放」，不提供跳转。自部署区域依次显示本机保存状态、HTTPS 地址、验证结果与确认按钮。长域名和实例标识可换行，缩小窗口或键盘出现后仍能滚动。四主题复用同一结构。

| 操作 | 结果与恢复 |
| --- | --- |
| 输入、验证 | 只执行首批匿名发现。输入变化或关闭面板后，旧结果不得重新启用保存。失败可修改或重试 |
| 确认保存 | 展示规范地址和实例 UUID，确认后整条写入本机偏好。只保留 origin、UUID 和 issuer。改站或同域换号均展示原记录，须明确替换。保存失败保留原选择并允许重试 |
| 游客冷启动 | 先读取该记录，仅对格式完整的记录按原地址重新发现。复验成功仅更新校验状态，失败不清空、不改写、不连接其他站点。读取失败可重试，损坏数据须重新验证后才能替换 |
| 登录 | 仅允许对当前构建配置的 Gateway 发起原有登录。已保存的自部署地址不参与创建认证、请求、缓存或实时连接对象。下批完成隔离后再接入 |

[选择控制器](../../Clients/radish.flutter/lib/features/connection/server_selection_controller.dart)使用偏好键 `radish.native.saved_server.v1`，仅写入 `origin`、`instanceId`、`issuer`。[选择面板](../../Clients/radish.flutter/lib/features/connection/server_selector.dart)是可编辑的 Flutter 代码原型。[登录控制器](../../Clients/radish.flutter/lib/core/auth/native_auth_controller.dart)在准备授权前统一取得用户确认。

| 组件预览 | 窗口与主题 | 复核重点 |
| --- | --- | --- |
| [登录前确认](design-sources/reviews/flutter-native/server-selection/v1/previews/login.png) | expanded · 1200 × 800 · 国风 | 实际登录地址、官方服务状态与自部署入口 |
| [验证后确认保存](design-sources/reviews/flutter-native/server-selection/v1/previews/confirm.png) | compact · 390 × 808 · 默认 | 规范地址、实例标识与确认操作 |
| [同域实例变更](design-sources/reviews/flutter-native/server-selection/v1/previews/changed.png) | medium · 800 × 830 · 暗夜 | 保留原记录，区分新旧标识并提示替换风险 |

预览由 Flutter 组件使用模拟数据离线渲染。[存储与恢复测试](../../Clients/radish.flutter/test/server_selection_cases.dart)和[组件测试](../../Clients/radish.flutter/test/smoke_server_selection_cases.dart)已覆盖登录确认、取消与回跳、启动复验、同域换号、重试、迟到响应、小窗口、键盘和四主题。真实 macOS 运行与双实例验收另计。

<a id="isolation"></a>

## 切换与数据归属

以下为后续接入边界。发现与选择不改现有回调、会话存储键或用户数据归属。

| 现状 | 接入时的处理 |
| --- | --- |
| [安全会话](../../Clients/radish.flutter/lib/core/auth/session_store.dart)使用固定键 `radish.auth.session.v1`，仅含令牌、用户 ID 与到期时间 | 新会话按规范 origin、实例 UUID、issuer 和账户 subject 隔离。同域换号、同号换域均需重新确认，旧凭据不得送往新目标 |
| [登录尝试](../../Clients/radish.flutter/lib/core/auth/native_auth_gateway.dart)使用 `radish.auth.oidc_attempt.v1`。[macOS](../../Clients/radish.flutter/macos/Runner/RadishNativeAuthCallbackPayloads.swift) 暂存一个回调，当前未传递 `iss` | 将实例、签发方、回调 URI、请求代次与 state、PKCE verifier、发起时间一起绑定。旧尝试失效。冷启动只恢复可证明归属且未过期的一次尝试 |
| [论坛、个人页及登录后目标](../../Clients/radish.flutter/lib/features/forum/data/forum_follow_up_store.dart)与 [Docs 最近阅读](../../Clients/radish.flutter/lib/features/docs/data/docs_follow_up_store.dart)使用无实例前缀的偏好键 | 登录前后分区，私域再按账户隔离。旧目标无法归属时留在原处且不展示、不跳转。内置本地主题可保留，商城权益需按新账户重取 |

1. **选择与恢复。** 先发现，再由用户确认替换。启动恢复前重新确认绑定。旧版会话缺少可验证的实例归属时隔离并要求重新登录。不得用当前编译地址、用户新填地址或[仅解码的 JWT](../../Clients/radish.flutter/lib/core/auth/auth_token_codec.dart)推断所有权。迁移中断后可重试，写入并核对新状态前保留旧数据。
2. **授权与退出。** 沿用 `radish-client`、系统浏览器、授权码与 PKCE S256。登录回调 `radish://oidc/callback` 只接受唯一、匹配的 state 和 issuer。授权成功和错误回调均先按 [RFC 9207 §2.4](https://www.rfc-editor.org/rfc/rfc9207.html#section-2.4) 逐字比较 `iss`，再消费对应尝试。缺失、重复、超时或迟到的回调不能换码、清掉新尝试或修改新会话。退出回调 `radish://oidc/logout-complete` 仅结束匹配的退出流程。
3. **切换与失败。** 先处理未保存编辑和未决写入，再撤销旧请求代次、停止实时连接和刷新。按实例重新创建请求客户端、仓库和页面状态。换码、刷新、401 重试及异步写回均复核所属代次，不把旧写操作重放到新实例。切换失败保留可恢复的原选择或显式重选，禁止静默连接官方服务。

## 实施顺序

| 批次 | 范围与出口 |
| --- | --- |
| 1. 发现（定向测试通过） | Auth 只读契约与 Flutter 独立校验，详见[首批验收](#discovery) |
| 2. 选择（离线测试通过） | [macOS 游客选择服务器](#selection)、确认保存、启动复验和失败恢复。自部署记录不接管登录或业务请求 |
| 3. 认证 | 登录、回调、换码、刷新、退出和旧版本升级，验证 A → B → A、旧回调和中断重试 |
| 4. 私域与切换 | 按实例复核缓存、通知、实时连接、深链、公开链接、未保存编辑与重启恢复 |
| 5. 双实例验收 | 同一 macOS 安装包连接两个隔离实例，按下列标准留证。官方服务与正式分发独立核对 |

Windows / Linux 随发布准备期平台专题验收。联邦、跨实例内容迁移、官方 Web 任意跨域认证和通用多后端兼容层后置。

## 验收标准

- 同一个未改动的候选安装包连接两个独立兼容实例并完成登录、读取、参与、退出和重启恢复；不得改构建参数或使用不同二进制代替切换。
- 官方与自部署路径按实际开放范围分别取得真实目标证据；官方尚未上线可独立验收自部署路径，未验收一侧明确标记未开放。完整双端点交付需两侧证据，两个测试实例只证明客户端机制。
- 旧实例凭据、私域缓存、相同对象 ID、延迟响应、OIDC 回调与通知不会进入另一实例；切换期间未保存内容有明确处理结果。
- 官方服务不可用时仍可选择兼容自部署实例；地址 / TLS / 协议错误有可理解提示，且不向错误目标发送凭据。
- 每个声明支持的平台独立验收；本规划不把现有 Android、iOS 或 macOS 的单实例运行证据升级为多实例完成。

## 文档归属

产品定位见[开发路线图](../development-plan.md)，壳层归属见[多壳层策略](shell-strategy.md)，平台与页面事实见[Flutter Native 专题](../features/flutter-native-product-ui-design.md)。本文是连接规划的详细来源；实施完成状态只在当前状态及对应验收记录中维护。许可证、发行授权和官方运营条款不由本规划修改。
