---
maintenance: living
status: partial
statusNote: Flutter 换码超时恢复已通过本机验证。macOS 和 Android 专用包已验双站主流程，Android 默认入口信任仍待复验，官方服务未开放。
---

# 官方客户端、官方端点与自部署实例连接规划

2027-01-01，Flutter [登录换码超时恢复](#authorization-code-timeout)已通过本机 HTTPS 和组件测试。Android 默认入口的双站登录仍需共同受信的 HTTPS。

Android 的[候选管理](#android-server-selection)、[实例认证](#android-auth-binding)与[运行时切换](#android-runtime-switch)已通过离线验证。手机和平板 AVD 上的专用包分批验证了[双站切换](#android-dual-instance)、[评论回流](#android-notification-return)和[断站恢复](#android-seventh)。

macOS 已通过[游客选择](#selection)、[认证隔离](#auth-binding)、[本地私域隔离](#local-privacy)和[运行时切换](#runtime-switch)的离线验证。[第五批](#dual-instance)用同一份 Release 跑通本机 A → B → A。

确认日期：2026-10-12（Asia/Shanghai）。

本文定义同一官方客户端连接不同 Radish 实例的产品要求、实施顺序与验收范围。[发现协议](#discovery)供 Auth 与 Flutter 共同使用。[切换与数据归属](#isolation)约束后续接入，官方服务开放与平台发行单独验收。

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

[启动装配](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/app/bootstrap.dart)从 [AppEnvironment](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/core/config/app_environment.dart) 取得构建时的默认 Gateway。Android 与 macOS 共用[原生服务器宿主](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/app/native_server_host.dart)，由[平台配置](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/app/platform_services.dart)限定能否启用服务器。两端均读取[已启用的实例](#runtime-switch)，按实际目标创建会话、认证、请求客户端和业务仓库。单独验证候选服务器不会替换这些对象或读取本地账户。Web 沿用实例同源部署，Radish.Api、数据库和 OIDC 客户端注册不变。

### 发现请求

[Flutter 发现客户端](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/core/network/native_instance_discovery.dart)只向用户指定的 HTTPS 根地址发送一次匿名 `GET /connect/radish-instance`。Gateway 用[现有路由](https://github.com/laugh0608/Radish/blob/dev/Radish.Gateway/appsettings.json)将 `/connect/**` 转交 Radish.Auth。[Auth 发现服务](https://github.com/laugh0608/Radish/blob/dev/Radish.Auth/OpenIddict/NativeInstanceDiscoveryService.cs)从部署配置读取实例标识，从 OpenIddict 的公开签发地址取得 issuer，不根据请求 Host、转发头或内部服务地址构造返回值。

- [Auth 配置](../guide/configuration.md#native-discovery)使用 `NativeConnection:InstanceId`。每个独立社区生成一次非零、带连字符的 UUID，备份时保存该标识。同一部署的副本、更新和原站恢复保持不变。独立克隆必须换号。该值公开返回，不得填写密钥或复用租户、机器、日志实例及客户端 ID。
- 入口采用 HTTPS、多段 ASCII DNS 名和 1–65535 端口。省略默认端口，主机转小写，允许一个根斜线。拒绝用户名密码、路径、查询、片段、IP、保留示例域和畸形端口。仅 development 另允许 `https://localhost` 及其显式端口，仍要求系统认可证书。局域网 IP、自签证书例外和路径前缀暂不支持。
- 独立 HTTP 请求不附带 Authorization、Cookie 或设备标识，不跟随重定向，不调用刷新逻辑。总时限 5 秒，响应体上限 8 KiB，按流累计。仅接受无压缩的 UTF-8 JSON，禁用缓存。失败时仅报告分类，不回显响应正文或用户输入。
- `404` 表示未开启或旧站点不支持，`503` 表示发现配置或服务暂不可用。证书不可信、超时、网络异常、重定向、非预期状态码、响应不合法、版本或能力不兼容、签发方不匹配均终止发现。失败不触发登录、保存、回退或清空当前选项。

<a id="discovery-failures"></a>

### 实例发现失败提示

候选地址验证、冷启动恢复和切换前复验共用以下提示。登录前复验保留原有的服务器验证提示。所有失败均终止本次发现，保留原站点记录和待处理的认证信息。

| 发现结果 | 分类 | 提示 |
| --- | --- | --- |
| 明确的 `CertificateException` | `untrustedCertificate` | 无法验证服务器证书，请核对域名和证书。 |
| 其他 `TlsException`，含 `HandshakeException` | `secureConnectionFailed` | 无法建立安全连接，请确认服务器正在运行，并检查网络、域名和证书后重试。 |
| `SocketException` | `network` | 无法连接服务器，请检查网络和地址。 |
| `TimeoutException` | `timeout` | 验证超时，请稍后重试。 |

握手可能在服务端发送证书前中断，证书校验失败也可能只返回握手异常。客户端按异常类型分类，不解析底层错误文本或错误码，也不放宽校验。安全连接失败提示无法单独证明站点停服或证书失效。

2026-12-23 在 macOS 用 Dart 3.12.0 对照本机回环连接，每种情形重复三次。服务端接收连接后不发证书即断开，以及出示不受信的自签证书，两者均抛出 `HandshakeException`，修复后均归为安全连接失败。自签证书未通过校验。端口无人监听时归为网络错误。

[发现测试](../../clients/radish.flutter/test/native_instance_discovery_test.dart)覆盖异常分类、单次请求、客户端关闭和发现流重试。[Android 组件测试](../../clients/radish.flutter/test/android_server_selection_cases.dart)核对三个入口的提示、重试及目标地址，验证失败后没有切站、改写记录、清除认证信息或打开浏览器。停服时保留和撤下转发的设备结果见[第七批](#android-seventh)。

### 200 响应

[Auth 接口](https://github.com/laugh0608/Radish/blob/dev/Radish.Auth/Controllers/NativeInstanceController.cs)返回独立的 `NativeInstanceVo`，使用宿主的 camelCase JSON。协议版本独立于产品版本和业务 API 版本。

| 字段 | v1 要求 |
| --- | --- |
| `voProduct` | 字符串 `radish` |
| `voInstanceId` | 小写带连字符的非零 UUID |
| `voIssuer` | 公开 HTTPS 根地址，必须与请求的规范 origin 加一个 `/` 逐字相同 |
| `voProtocolMin`、`voProtocolMax` | 正整数闭区间，当前服务端为 [1, 1]，客户端要求包含 1 |
| `voCapabilities` | 字符串数组，至少包含 `oidc-code-s256` 和 `authorization-response-iss`。未知能力与新增字段不参与选址 |

成功结果只包含校验后的实例标识、原始目标规范化得到的 Gateway 和确认过的 issuer。API、授权、换令牌、退出均沿用该 Gateway 下的固定路径。服务端不能指定另一个目标或要求放宽 TLS。发现表示协议兼容，不能证明登录可用、站点为官方或业务 API 健康。

### 首批验证

- [Auth 测试](https://github.com/laugh0608/Radish/blob/dev/Radish.Api.Tests/Auth/NativeInstanceDiscoveryTest.cs)用内存请求核对 GET 路由、匿名访问、禁用与配置错误、伪造 Host、缓存控制、响应类型和字段。校验 Gateway 的既有路径归属，并对照 OpenIddict 授权响应处理器实际生成的 `iss`。
- [Flutter 测试](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/test/native_instance_discovery_test.dart)用受控传输核对规范化、TLS 失败、无凭据、超时、跨域和同域跳转、错误状态、响应上限、类型和能力校验。两端采用[同一成功样本](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/test/fixtures/native_instance_v1.json)。
- 首批只做离线验证。两台服务器的实际 Gateway 证书、issuer、登录及恢复见[第五批联验](../records/f4-flutter-native-macos-dual-instance-runtime-2026-12-12.md)。

<a id="selection"></a>

## 第二批 · macOS 游客选择服务器

**入口与权限。** 游客账户菜单的「服务器选择」可管理本机记录或[确认切换](#runtime-switch)。游客从任意入口发起登录时，先显示同一面板，只有明确点击「在当前服务器登录」才可以记录登录回跳目标、生成授权尝试和打开浏览器。关闭面板、验证、保存均不触发登录。已登录用户可查看当前服务器，须先退出再切换。[Android](#android-runtime-switch)沿用这些入口，未启用的候选需手动验证。iOS 与其他平台维持原流程。

**面板结构。** 继承主题选择器的窗口分级、语义色和焦点规则。compact 用可滚动底部面板，medium / expanded 用限宽对话框。标题和关闭按钮下先显示当前实际使用的地址，登录确认按钮只属于该区域。官方服务显示「暂未开放」，不提供跳转。自部署区域依次显示本机保存状态、HTTPS 地址、验证结果与确认按钮。长域名和实例标识可换行，缩小窗口或键盘出现后仍能滚动。四主题复用同一结构。

| 操作 | 结果与恢复 |
| --- | --- |
| 输入、验证 | 只执行首批匿名发现。输入变化或关闭面板后，旧结果不得重新启用保存。失败可修改或重试 |
| 确认保存 | 展示规范地址和实例 UUID，确认后整条写入本机偏好。只保留 origin、UUID 和 issuer。改站或同域换号均展示原记录，须明确替换。保存失败保留原选择并允许重试 |
| 游客冷启动 | 先读取该记录，仅对格式完整的记录按原地址重新发现。复验成功仅更新校验状态，失败不清空、不改写、不连接其他站点。读取失败可重试，损坏数据须重新验证后才能替换 |
| 登录 | 只在当前启用的服务器上发起登录。未启用过其他实例时使用构建配置。保存候选地址不改变当前登录或业务请求 |

[选择控制器](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/features/connection/server_selection_controller.dart)使用偏好键 `radish.native.saved_server.v1`，仅写入 `origin`、`instanceId`、`issuer`。[选择面板](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/features/connection/server_selector.dart)是可编辑的 Flutter 代码原型。[登录控制器](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/core/auth/native_auth_controller.dart)在准备授权前统一取得用户确认。

| 组件预览 | 窗口与主题 | 复核重点 |
| --- | --- | --- |
| [登录前确认](https://github.com/laugh0608/Radish/blob/dev/Docs/frontend/design-sources/reviews/flutter-native/server-selection/v1/previews/login.png) | expanded · 1200 × 800 · 国风 | 实际登录地址、官方服务状态与自部署入口 |
| [验证后确认保存](https://github.com/laugh0608/Radish/blob/dev/Docs/frontend/design-sources/reviews/flutter-native/server-selection/v1/previews/confirm.png) | compact · 390 × 808 · 默认 | 规范地址、实例标识与确认操作 |
| [同域实例变更](https://github.com/laugh0608/Radish/blob/dev/Docs/frontend/design-sources/reviews/flutter-native/server-selection/v1/previews/changed.png) | medium · 800 × 830 · 暗夜 | 保留原记录，区分新旧标识并提示替换风险 |

预览由 Flutter 组件使用模拟数据离线渲染。[存储与恢复测试](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/test/server_selection_cases.dart)和[组件测试](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/test/smoke_server_selection_cases.dart)已覆盖登录确认、取消与回跳、启动复验、同域换号、重试、迟到响应、小窗口、键盘和四主题。真实 macOS 运行与双实例验收另计。

<a id="auth-binding"></a>

## 第三批 · macOS 实例认证隔离

[平台装配](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/app/bootstrap.dart)对 macOS 和 [Android](#android-auth-binding) 启用实例复验。认证目标取自当前装配的服务器，Gateway、Auth、API 必须同源。已启用实例在每次复验时都须符合用户确认的 origin、UUID 和 issuer。iOS 沿用原有登录与密钥存储流程。

**部署与升级影响。** Auth 默认不开放发现。为当前服务器[配置稳定实例 UUID](../guide/configuration.md#native-discovery)并使用受信任的 HTTPS 证书后，macOS 用户才能登录。旧版用户升级后需重新登录。首次使用构建配置而发现未开启时仅可作为游客访问。已有启用记录的冷启动复验失败时，先进入[恢复页](#runtime-switch)。复验不放宽本地开发证书校验。

| 环节 | 已接入的约束 |
| --- | --- |
| [安全存储](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/app/platform_services.dart) | macOS Keychain 使用 `radish.auth.session.v2` 和 `radish.auth.oidc_attempt.v2`，分别保存一个活动会话和一次待完成的登录。两者均记录规范 origin、实例 UUID 和 issuer，会话另含用户 subject。原 `v1` 键原地保留，不读、不迁移、不删除 |
| [登录](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/core/auth/native_auth_controller.dart) | 用户明确选择当前服务器后先匿名发现，再记录回跳并打开系统浏览器。沿用 `radish-client`、授权码和 PKCE S256。一次尝试绑定实例、随机 state、verifier、redirect URI 和发起时间，有效期 15 分钟 |
| [回调通知](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/macos/Runner/AppDelegate.swift) | macOS 收到格式合法的回调后，先存入内存，再通过 `radish.flutter/native_auth` 发出无参数的 `callbackAvailable`。无需再切换前台。窗口启动、恢复前台与通知都走 `takePendingCallback` 一次性读取。读取中再收到通知会串行复查，空通知不会取消登录。切站后由新实例接管通道 |
| [原生回调](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/macos/Runner/RadishNativeAuthCallbackPayloads.swift) | `radish://oidc/callback` 只接受唯一的 state、iss 和互斥的 code 或 error。拒绝重复参数、用户信息、端口、片段和首尾空白。成功和错误回调均按 [RFC 9207 §2.4](https://www.rfc-editor.org/rfc/rfc9207.html#section-2.4) 逐字比较 `iss`，匹配 state 并复验实例。通过后才消费对应尝试，冷启动沿用相同规则 |
| [冷启动](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/core/auth/session_controller.dart) | 读取钥匙串超过 10 秒可[继续等待或进入游客](../features/flutter-native-product-ui-design.md#macos-session-recovery)。已有记录先复验实例，身份不符或复验失败时只保留记录，不发送旧刷新令牌。访问令牌余期不超过 30 秒时，须等刷新成功且保存完成后才显示账户 |
| [刷新](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/core/auth/session_refresh_service.dart) | 同一代会话的同一份凭据合并并发刷新。刷新请求从连接到读完响应共用 15 秒，超时关闭连接。核对 subject、实例和到期时间，保存前后都要确认仍有效。冷启动刷新失败或运行中访问令牌已经过期且刷新失败时退到游客。临时失败保留本机记录，明确失效的 `invalid_grant` 清除会话 |
| [带凭据请求](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/core/network/radish_api_client.dart) | 换码、刷新和带令牌业务请求禁止跟随重定向。业务请求限 Gateway 同源，发送、响应与首次 401 重试核对会话代次。旧结果不得借用新会话重发 |
| 退出 | 退出或重新登录使旧请求失效。按顺序完成本机写入，旧刷新不得恢复身份或重发业务请求。仍有任一代刷新未结束时不能切站。本地清理后复验原实例，匹配才打开浏览器退出。浏览器退出失败时保留本地退出结果并提示。只有匹配当前退出 state 的 `radish://oidc/logout-complete` 才结束该次浏览器流程 |

[认证隔离测试](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/test/instance_auth_test.dart)、[匿名发现与请求测试](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/test/native_instance_discovery_test.dart)、[游客组件测试](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/test/smoke_server_selection_cases.dart)与 [Swift 回调测试](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/macos/RunnerTests/RunnerTests.swift)使用模拟实例、本机内存存储和离线回调。系统浏览器、Keychain 和两站的运行证据见[第五批](#dual-instance)。

<a id="authorization-code-timeout"></a>

## Flutter 登录换码超时与恢复

浏览器授权尝试有效期为 15 分钟。回调校验通过后，[共享换码服务](../../clients/radish.flutter/lib/core/auth/authorization_code_exchange_service.dart)向 `/connect/token` 发起请求，连接、发送和读取完整响应共用 **15 秒**。分段返回不延长时限。超时关闭连接，恢复游客操作，不重发授权码。重试须重新发起授权。Android 和 macOS 也可切站，iOS 仍使用构建指定的站点。

2027-01-01，本机 HTTPS 测试服务只返回 4 字节后保持连接。修复前等待 17 秒仍无法切站。修复后约 15 秒提示超时，允许切站。手动重登成功后旧响应未覆盖新会话，服务端每个授权码只收到一次。

[自动回归](../../clients/radish.flutter/test/authorization_code_exchange_cases.dart)覆盖迟到连接不写凭据、响应头停滞、正文断流和旧回调隔离。[Android 手机组件测试](../../clients/radish.flutter/test/android_server_selection_cases.dart)验证原站重登及切站登录。使用内存回调和测试凭据，未在设备或真实 Auth 上重跑。

<a id="local-privacy"></a>

## 第四批 · macOS 本地私域隔离

[应用装配](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/app/app.dart)根据已验证的会话选择[最近访问存储](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/app/instance_follow_ups.dart)。游客保存的候选服务器和未验证的旧数据都不能决定分区。[Android](#android-auth-binding)复用这套分区，iOS 和其他平台沿用原路径。

| 数据 | 存储与生效范围 |
| --- | --- |
| [论坛与最近公开主页](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/features/forum/data/forum_follow_up_store.dart)、[Docs 最近阅读](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/features/docs/data/docs_follow_up_store.dart) | 游客记录仅保留在当前游客会话的内存。登录后按实例和账户分别读写本机偏好，退出后新建空白游客记录。同一账户刷新令牌保留本区，重新登录同一实例和账户可恢复。旧版全局记录原地保留，不读取、不迁移、不清除 |
| [登录回跳](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/core/auth/native_auth_gateway.dart) | 标签页和明确指定的帖子目标随 `radish.auth.oidc_attempt.v2` 写入本机钥匙串，不进入授权 URL 或长期会话。只有匹配的授权尝试完成换码且会话保存成功后，壳层才可取用一次。论坛列表登录不会导入游客上次读过的帖子。既有详情页在前台时就地恢复，发帖、回复和购买提示只响应发起它们的那次登录 |
| [外观主题](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/core/theme/radish_theme_controller.dart) | 内置主题偏好在本机共用。实例标识、地址、签发方或账户变化时清空旧权益和预览，按当前会话重新获取。旧请求、迟到的本机偏好写入不能替新账户激活或停用权益 |

偏好键使用 `radish.follow_up.v2.<摘要>.<原键>`。摘要对依次包含规范 origin、实例 UUID、issuer、账户 subject 的 JSON 数组按 UTF-8 计算 SHA-256，不含令牌。摘要只用于分区，偏好内容仍按本机非敏感数据处理。切换身份后旧存储对象失效，[壳层](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/features/shell/presentation/radish_flutter_shell.dart)丢弃过期读取，离开登录账户时重建导航，关闭旧菜单和页面。

离线验证覆盖[同一用户跨实例、换号、换域及延迟读写](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/test/instance_follow_ups_test.dart)、[冷启动与错误回调](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/test/instance_auth_test.dart)、[菜单和回跳](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/test/smoke_server_selection_cases.dart)以及[主题权益](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/test/radish_theme_controller_test.dart)。

<a id="runtime-switch"></a>

## 第四批 · macOS 运行时切换

**选择与启用。** 游客从账户菜单进入「服务器选择」，验证并保存地址后，点击「切换到已保存的服务器」核对目标。切回构建服务器也须先验证并确认。登录前的面板只能管理候选或登录当前服务器。游客和已登录用户都可在账户菜单查看当前地址。

| 场景 | 处理与恢复 |
| --- | --- |
| 启动 | [启用记录](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/features/connection/active_server_store.dart)使用独立偏好键 `radish.native.active_server.v1`，只保存规范 origin、UUID 和 issuer。没有启用记录时维持原构建配置，旧候选不会接管请求。有记录则先匿名复验，匹配后才装配业务和读取会话 |
| 启动失败 | 读取失败、损坏、无法发现或身份不符均停在恢复页，可重试或显式重选。不会自动连接构建服务器或官方服务。同域换号、同号换域都要核对新旧身份 |
| 草稿与写入 | 仅从主窗口游客菜单切换。先退出[帖子详情](../features/flutter-native-product-ui-design.md#forum-detail-leave)、个人资料或付款窗口。主窗口的发帖草稿即使藏在其他标签页也需明确放弃。取消或切换失败时保留草稿。认证、刷新、会话写入、业务 POST / PUT 和 401 重试未结束时拒绝切换 |
| 确认切换 | 再次匿名发现并比对确认目标。清理并回读 macOS 两个活动 Keychain `v2` 键，阻止暂停的会话和旧授权在切回时恢复。随后写入并回读启用记录。清理或保存失败时不替换当前页面，提示重试或重选。已清理的登录尝试和暂停会话不会还原，旧版 `v1` 数据保留 |
| 进入新实例 | [原生服务器宿主](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/app/native_server_host.dart)撤销旧[请求作用域](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/core/network/radish_api_client.dart)，关闭在途读取并拒绝迟到响应和旧窗口的切换操作，清空图片缓存以防同域换号后复用旧头像。[重新装配](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/app/bootstrap.dart)认证、会话、API、业务仓库、主题、最近访问与路由，从游客首页开始。匿名业务请求也限制同源并禁止重定向 |
| 通知与链接 | 通知随新账户重新拉取，[公开链接](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/shared/widgets/public_link_copy_panel.dart)从当前 Gateway 生成。macOS 只消费匹配本次授权的 OIDC 回调，不导入无实例归属的业务深链。当前 Flutter 无实时连接，未新增推送或通用深链能力 |

[选择面板](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/features/connection/server_selector.dart)、[切换确认](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/features/connection/server_switch_dialog.dart)与[恢复页](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/app/native_server_host.dart)为可编辑代码原型。以下预览由 Flutter 组件离线渲染，已复核地址、操作区和窄窗换行。

| 组件预览 | 窗口与主题 | 复核重点 |
| --- | --- | --- |
| [启用候选](https://github.com/laugh0608/Radish/blob/dev/Docs/frontend/design-sources/reviews/flutter-native/server-selection/v2/previews/switch.png) | expanded · 1200 × 910 · 国风 | 区分当前与已保存的服务器，单独提供切换操作 |
| [草稿确认](https://github.com/laugh0608/Radish/blob/dev/Docs/frontend/design-sources/reviews/flutter-native/server-selection/v2/previews/draft.png) | compact · 390 × 808 · 默认 | 核对两个实例，取消保留或明确放弃草稿 |
| [启动恢复](https://github.com/laugh0608/Radish/blob/dev/Docs/frontend/design-sources/reviews/flutter-native/server-selection/v2/previews/recovery.png) | medium · 800 × 730 · 国风 | 失败地址、重试与重选，未显示业务内容 |

[运行时切换测试](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/test/runtime_server_cases.dart)用内存 HTTP、存储和浏览器通道替身检查 A → B → A、同一账户 ID 的独立登录退出、同一帖子 ID 的不同内容、同域换号、通知凭据、公开链接、重启、草稿、写入、失败重试和迟到回调。实际 Keychain、系统浏览器及同一安装包的双实例联验归入第五批。

<a id="isolation"></a>

## 切换与数据归属

macOS 与 Android 按[当前启用的实例](#runtime-switch)重新装配认证、存储和请求客户端。同域换号、同号换域均需重新确认，旧凭据不得送往新目标。

1. **选择与恢复。** 先发现，再由用户确认替换。启动恢复前重新确认绑定。旧版会话缺少可验证的实例归属时隔离并要求重新登录。不得用当前编译地址、用户新填地址或[仅解码的 JWT](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/core/auth/auth_token_codec.dart)推断所有权。迁移中断后可重试，写入并核对新状态前保留旧数据。
2. **切换与失败。** 先处理未保存编辑和未决写入，再撤销旧请求代次、停止实时连接和刷新。按实例重新创建请求客户端、仓库和页面状态。换码、刷新、401 重试及异步写回均复核所属代次，不把旧写操作重放到新实例。切换失败保留可恢复的原选择或显式重选，禁止静默连接官方服务。

<a id="android-server-selection"></a>

## Android 第二批 · 验证和保存候选服务器

首批评估确认复用[匿名发现](#discovery)、[选择面板](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/features/connection/server_selector.dart)与[候选记录](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/features/connection/server_selection_controller.dart)。Android 与 macOS 均采用 `switching`，只有 macOS 启动时会主动复验未启用的候选。iOS 及未支持平台关闭入口。候选管理、活动实例和认证各自有明确的启用条件。

| 场景 | Android 当前行为 |
| --- | --- |
| 查看 | 游客从账户菜单打开「服务器选择」。手机用底部面板，平板用限宽对话框。展示实际使用的 Gateway、官方服务未开放状态和已保存的候选。已登录时菜单只显示当前站点，无管理操作 |
| 验证 | 仅对用户主动提交的候选地址匿名请求 `GET /connect/radish-instance`。即使 Android 本地开发构建允许特定证书例外，发现仍要求受信任的 HTTPS、兼容协议与能力、合法实例 UUID 和同源 issuer。禁止携带凭据、跟随跳转或使用返回值改写认证地址 |
| 保存与返回 | 展示核验结果，确认保存或替换后才写入 `radish.native.saved_server.v1`，只含 origin、实例 UUID 和 issuer。改址或同域换号均须重新确认。验证失败、编辑或确认前返回都保留原记录。系统返回先关闭面板 |
| 重启 | 仅读取本机候选，不主动访问未启用的地址。若候选与[启动复验](#android-runtime-switch)通过的活动站点完全相同，沿用本次复验结果 |
| 登录与业务 | 使用已启用的站点，无启用记录时使用构建地址。保存候选不触发登录。登录前确认当前地址并独立复验，候选验证结果不能替代本次复验 |

第二批 `699c5fed` 引入共享宿主与候选管理。[Android 组件测试](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/test/android_server_selection_cases.dart)使用内存 HTTP、平台通道和存储替身，覆盖手机键盘与返回、平板替换和候选恢复。

<a id="android-auth-binding"></a>

## Android 第三批 · 实例认证隔离

第三批 `f54a8e95` 在[平台装配](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/app/platform_services.dart)中为 Android 构建站点启用实例认证。[第四批](#android-runtime-switch)沿用同一套规则，将认证绑定到当前启用的服务器。游客可以在账户菜单查看实际地址，也可在登录前关闭确认面板。

| 环节 | 规则 |
| --- | --- |
| 升级与存储 | [Android 安全存储](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/core/storage/secure_value_store.dart)使用独立的 `radish_auth_v2` 命名空间和 `radish.auth.session.v2`、`radish.auth.oidc_attempt.v2` 两个键。原 `radish_auth_v1`、旧原生偏好和全局最近访问保留在原处，不读、不迁移、不删除。升级后须重新登录 |
| 确认登录 | 点击「在当前服务器登录」后复验当前 Gateway。发现未开启、证书不受信或身份不符时不写新授权尝试，不打开浏览器，不改用其他地址。开发证书例外仅适用于允许的本地匿名业务请求 |
| 回调入口 | [MainActivity](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/android/app/src/main/kotlin/com/radish/client/MainActivity.kt)接收冷启动和 `singleTop` 的 `onNewIntent`。关闭 Flutter 默认深链分发。有效回调仅保存在有界内存队列中，前台用无参数的 `callbackAvailable` 通知。启动、恢复前台和通知均经 `takePendingCallback` 串行读取。未取出的回调不会写入磁盘 |
| 回调校验 | [原生解析](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/android/app/src/main/kotlin/com/radish/client/RadishNativeIntentPayloads.kt)限定 `radish://oidc/callback` 与 `radish://oidc/logout-complete`，拒绝用户信息、端口、片段、编码路径别名和解码后重复参数。登录成功与错误均要有 state、`iss` 及唯一的 code 或 error。退出要求 state，禁止携带 code 或 error |
| 授权与退出 | 复用[认证控制器](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/core/auth/native_auth_controller.dart)。登录尝试有效期 15 分钟。比对 state、回调地址和完整 issuer，重新发现并核对 origin、实例 UUID 与 issuer 后才消费本次尝试，成功回调凭 PKCE 换码。错误站点的回调不能消费正确尝试。退出先清本地会话，再复验原站并打开浏览器，仅接受当前退出 state |
| 恢复与刷新 | 恢复或刷新前复验原实例，身份不符时暂停会话，保留原记录，不发令牌。换码、刷新和带凭据请求严格校验证书并禁止重定向。请求按会话代次隔离，旧响应不能恢复已退出的账户 |
| 本地记录与跳转 | 沿用[实例与账户分区](#local-privacy)。游客最近访问仅在内存中，登录回跳随本次授权尝试保存。没有实例归属的 Android `forum_post_id` 外部跳转暂停，站内通知仍走当前会话 |

[Android JVM 测试](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/android/app/src/test/kotlin/com/radish/client/RadishNativeIntentPayloadsTest.kt)检查 URI 与队列，[Flutter 测试](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/test/android_server_selection_cases.dart)覆盖登录确认、前台与冷启动回调、错误签发方、重复回调、恢复、刷新、退出和旧数据保留。Debug APK 离线构建与签名校验通过。既有 P6 双 AVD 证据仅覆盖原 UI。新包的浏览器回调、进程重建和设备信任结果见[第五批](#android-dual-instance)。

<a id="android-runtime-switch"></a>

## Android 第四批 · 私域隔离与运行时切换

Android 与 macOS 共用[切换流程](#runtime-switch)和[实例与账户分区](#local-privacy)。游客在账户菜单选择「服务器选择」，验证并保存候选，再核对新旧站点并确认切换。已登录时须先退出。登录前的面板只管理候选或登录当前服务器。切回构建站点同样需要验证和确认。

| 环节 | Android 行为 |
| --- | --- |
| 冷启动 | [活动记录](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/features/connection/active_server_store.dart)使用独立的 `radish.native.active_server.v1`。仅在记录不存在时使用构建配置。有记录则先匿名复验 HTTPS origin、实例 UUID 和 issuer，再读取会话。读取失败、记录损坏、站点不可达或身份变化时停在恢复页，只能重试或重新选择，不回退到其他站点 |
| 返回与草稿 | 确认前返回保留原页面和论坛发帖草稿。即使草稿在其他标签页，也须明确同意放弃。切换执行中，系统返回不能中断操作。根页返回保留 Android 任务退到后台的行为 |
| 未完成操作 | 认证、刷新、会话写入、业务写入、候选保存或内置主题偏好写入期间阻止切换。待登录记录和暂停的会话按下述顺序清理，迟到的浏览器回调不得恢复原账户 |
| 确认与失败 | [宿主](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/app/native_server_host.dart)再次匿名核对目标，清理并回读[两个 v2 凭据键](#android-auth-binding)，再保存并回读活动记录。只有与目标完全相符才换站。清理或保存失败时保留原页面与草稿，已清理的凭据不恢复。旧版数据原地保留 |
| 新站点 | 旧请求失效，清空 Flutter 图片缓存及活跃图片引用，重新创建会话、仓库、主题和导航，从游客首页开始。内置主题本机共用，权益、最近访问和通知随实例与账户重新加载。公开链接使用当前 Gateway |
| 通知与外部入口 | [壳层](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/features/shell/presentation/radish_flutter_shell.dart)在加载通知、标为已读和打开详情时复核会话，退出后丢弃迟到结果。无实例归属的外部 `forum_post_id` 继续停用 |

[Android 离线用例](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/test/android_server_selection_cases.dart)用 HTTP、平台通道和存储替身验证 A → B → A，覆盖两站同编号的账户、帖子与通知、延迟已读、返回、草稿、图片、重启和单站故障。Flutter 全量 600 项及 Android JVM 10 项通过，静态分析、Debug 构建与 APK 签名校验通过。

<a id="android-dual-instance"></a>

## Android 第五批 · 双实例验收

[2026-12-17 验收记录](../records/f4-flutter-native-android-dual-instance-2026-12-17.md)分别登记两份 Release APK 的摘要和结果。两台 API 35 AVD 的 Chrome 均信任本轮用户 CA，原包无法完成严格发现。**原包未通过双实例验收**。复验须使用 Flutter 与浏览器共同信任的 HTTPS，保持原包与严格校验。

单独加载本轮 CA 的专用包在手机和平板上均完成登录回调、同编号帖子评论、退出切换、最近阅读分区及草稿保护。B 站断开后重建进程，两端均停在恢复页，恢复后继续 B 会话。当时的专用包在 ADB 转发下可能将断站提示为证书错误。

[站内通知](../guide/flutter-mobile-handoff.md#通知列表与-forum-回流)在第五批已验证读取和已读按站点隔离。当时新评论在旧列表中没有跳转目标。12 月 22 日，[共享层](../features/notification-center-deepening.md#flutter-forum-target)改用收件箱论坛目标与单组已读，模拟 A → B → A 回归通过。无归属外部跳转继续停用。下一批结果见下节。

<a id="android-notification-return"></a>

## Android 第六批 · 真实评论通知回流

[第六批实测](../records/f4-flutter-android-notification-return-2026-12-22.md)覆盖 `a3b228c6`。临时 CA 专用 Release 在手机与平板完成 A → B → A，验证同编号不同公开 ID 的帖子、评论定位、失效目标、单组已读与来源返回。切回 A 后两端均读取 A 站已读状态。B 站停服且保留反向转发时，该包提示证书问题。[共享层修复与验证](#discovery-failures)在本批实测后完成。

两台 Chrome 均能验证本站证书。第五批原包和新版默认入口 Release 均未通过本机 CA 信任检查。后续使用共同受信的两套 HTTPS 入口按 APK 摘要分别复验，重新启动环境前单独确认。

<a id="android-seventh"></a>

## Android 第七批 · 断站与恢复

[2027-01-01 实测](../records/f4-flutter-android-recovery-2027-01-01.md)在两台 API 35 AVD 上确认，临时 CA 专用包在验证已保存的 B 和冷启动恢复 B 时，停服但保留反向转发提示安全连接失败，撤下转发提示无法连接。恢复原入口后两端均能继续 B 的会话，无须重新换码。双站通知回流、已读隔离及返回来源通过。

实例发现与公开内容读取使用不同的请求路径。[共享 API 客户端](../../clients/radish.flutter/lib/core/network/radish_api_client.dart)在 TLS 失败时先检查实例和会话归属，再向页面报告安全连接失败。发现页首次失败显示重试，刷新失败保留原快照。实例发现仍按[异常类别](#discovery-failures)处理。

第五批原包和第七批默认入口仍未通过本机 CA 的信任检查。浏览器能够登录所需的 HTTPS 入口，不能据此推断默认包也信任该入口。后续用两套共同受信的站点按包分别验收，保持严格证书校验。

## 实施顺序

| 批次 | 范围与出口 |
| --- | --- |
| 1. 发现（定向测试通过） | Auth 只读契约与 Flutter 独立校验，详见[首批验收](#discovery) |
| 2. 选择（离线测试通过） | [macOS 游客选择服务器](#selection)、确认保存、启动复验和失败恢复。[Android](#android-server-selection)启动时不主动访问未启用的候选 |
| 3. 认证（离线测试通过） | [macOS 实例认证隔离](#auth-binding)与 [Android 实例认证](#android-auth-binding)，覆盖登录、冷回调、[换码超时恢复](#authorization-code-timeout)、刷新、退出和旧版本升级。macOS 真实 A → B → A 见第五批 |
| 4. 私域与切换（离线测试通过） | [本地私域隔离](#local-privacy)、[macOS](#runtime-switch) 与 [Android](#android-runtime-switch) 运行时切换，覆盖未保存编辑、请求、通知、公开链接和冷启动恢复 |
| 5. 双实例验收 | [macOS 同一份 Release](#dual-instance) 完成本机主流程。[Android 专用包](#android-dual-instance)完成双 AVD 切站与[通知回流及断站恢复](#android-seventh)，默认入口信任待复验。官方服务与正式分发独立核对 |

<a id="ios-scope"></a>

### 其他平台的适用范围

- **iOS** 的[平台配置](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/app/platform_services.dart)为 `ServerSelectionMode.disabled`。[启动流程](https://github.com/laugh0608/Radish/blob/dev/Clients/radish.flutter/lib/app/bootstrap.dart)使用构建配置的 Gateway，沿用既有登录、Keychain 与本地偏好，不提供运行时选站。P7-C 只验证了模拟器上的既有流程，P7-D1 只完成 Internal TestFlight 准备。P7-D2 / D3 仍受付费会员和可测试真机条件限制，D4 后置，详见 [Native 专题](../features/flutter-native-product-ui-design.md)。
- 恢复 iOS 平台工作或计划对外声明 iOS 支持实例切换时，再核对本专题适用范围。若纳入切换，按上表逐批核对发现、选择、认证隔离、私域与切换，并按[验收标准](#验收标准)单独取证。Android、macOS 的结果不能代替 iOS 验收。此处不调整 P7 的签名、真机或分发门禁。
- **Windows / Linux** 随发布准备期 P8-C / D / E 核对，先按实际设备复核平台条件，参见 [Windows 实施与验收方案](../features/flutter-native-p8c-windows-plan.md)。

联邦、跨实例内容迁移、官方 Web 任意跨域认证和通用多后端兼容层后置。

<a id="dual-instance"></a>

## 第五批 · macOS 双实例验收

[构建与验收准备记录](../records/f4-flutter-native-macos-dual-instance-preparation-2026-12-12.md)给出本地候选摘要、端口、实例身份、存储隔离和清理范围。应用最低系统版本为 [macOS 13.0](../features/flutter-native-product-ui-design.md#macos-build-compatibility)。

[本机运行记录](../records/f4-flutter-native-macos-dual-instance-runtime-2026-12-12.md)覆盖同一份 development 配置 Release 的 A → B → A。两站分别登录同一数字账户 ID，核对同编号帖的正文、评论、最近阅读和通知。实测覆盖热回调、冷回调、会话重启、单站故障、切换取消与目标复验失败。主窗口中未发布的论坛发帖草稿会得到保护。该候选在两个实例中都复现了直接返回丢失未发根评论的问题。

[详情页复验](../records/f4-flutter-native-macos-detail-leave-2026-12-12.md)在两站同编号问答帖上验证了[六类输入的返回保护](../features/flutter-native-product-ui-design.md#forum-detail-leave)。修正评论编辑窗口与回答回执后，同一份新 Release 在两站完成提交、重新进入与数据隔离检查。两站退出后均确认 v2 会话与授权尝试已清空。

[会话与回调复验](../records/f4-flutter-native-macos-session-recovery-2026-12-12.md)覆盖同包重启、访问与刷新令牌自然过期、刷新超时、401 重试、刷新期间退出与切站、旧站读取取消，以及窗口在前台与应用已退出时的登录回调。更换 ad-hoc 构建后，系统可能暂缓读取钥匙串。已验证[继续等待与跳过本次恢复](../features/flutter-native-product-ui-design.md#macos-session-recovery)，不保证不同签名间直接沿用登录。

两站 `/connect/radish-instance` 与原生固定路径可用。官方服务、其他平台及正式分发未纳入此次结论。

**标准 OIDC 元数据入口。** 首次联验时旧 Gateway 将发现请求发往已隔离的前端，两站均返回 502。增加[标准发现和 JWKS 精确路由](../guide/gateway.md#oidc-discovery)后，[本机 HTTPS 双实例验收](../records/gateway-oidc-https-2026-12-17.md)确认两站重启后仍返回各自的签名公钥，单站 Auth 故障不影响另一站。Flutter 继续使用原生实例发现和固定同源登录路径。

**运行前核对。** 两套 Auth 分别配置稳定 UUID 和独立密钥，API 按所在实例的签发方和签名证书验签，Gateway 各自只转发至本站。两套数据目录和浏览器会话分开。两个 localhost 端口可以区分 origin，但同一浏览器的 Cookie 不按端口隔离。须使用干净的测试浏览器环境，换站前确认上次退出和会话隔离。不得修改原有用户会话、复用开发库或放宽 TLS 校验。

## 验收标准

- 同一个未改动的候选安装包连接两个独立兼容实例并完成登录、读取、参与、退出和重启恢复；不得改构建参数或使用不同二进制代替切换。
- 官方与自部署路径按实际开放范围分别取得真实目标证据；官方尚未上线可独立验收自部署路径，未验收一侧明确标记未开放。完整双端点交付需两侧证据，两个测试实例只证明客户端机制。
- 旧实例凭据、私域缓存、相同对象 ID、延迟响应、OIDC 回调与通知不会进入另一实例；切换期间未保存内容有明确处理结果。
- 官方服务不可用时仍可选择兼容自部署实例；地址 / TLS / 协议错误有可理解提示，且不向错误目标发送凭据。
- 每个声明支持的平台独立验收；本规划不把现有 Android、iOS 或 macOS 的单实例运行证据升级为多实例完成。

## 文档归属

产品定位见[开发路线图](../development-plan.md)，壳层归属见[多壳层策略](shell-strategy.md)，平台与页面事实见[Flutter Native 专题](../features/flutter-native-product-ui-design.md)。本文是连接规划的详细来源；实施完成状态只在当前状态及对应验收记录中维护。许可证、发行授权和官方运营条款不由本规划修改。
