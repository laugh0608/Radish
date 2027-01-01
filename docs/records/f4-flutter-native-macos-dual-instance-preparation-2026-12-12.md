# macOS 双实例验收准备 · 2026-12-12

**结论。** 第五批已完成本机候选构建、封存、解包复核和双实例配置检查。未启动客户端、浏览器或后端，未建库、未登录、未写业务数据。正式运行仍需单独授权。[当前验收标准](../frontend/client-server-connection-plan.md#dual-instance)与[既有 P8-B2 单实例证据](./f4-flutter-native-p8b2-macos-local-runtime-acceptance-closure-2026-09-05.md)分别保留。

## 候选身份

构建来自 `dev@14e8470f` 加本地认证、私域隔离、运行时切换与构建改动。后续联验以**同一个已验摘要的包**为准，不能仅凭分支、版本名或相同源码认定产物一致。

| 项目 | 实测值 |
| --- | --- |
| 主机 | Apple Silicon，macOS 27.0.1，Xcode 27.2（27B52），Flutter 3.44.0 stable |
| 候选 | `Radish.app`，`com.radish.client`，`26.8.2+1`，URL scheme `radish` |
| 配置 | Release 编译，应用环境默认 development，初始 Gateway 为 `https://localhost:5000`，未启用开发证书例外 |
| 本机留存 | `artifacts/native-connection/Radish-26.8.2-macos-local-5b8a90d92baa.zip`，属于本机忽略目录，不提交、不分发 |
| ZIP SHA-256 | `3fb4ac6df02cb07f7d40300a20b25c436eae525fb8d960a79b6a331313b3be82` |
| 应用内容 SHA-256 | `5b8a90d92baa274f71a6208605294d3cca4e3141488957d9852f78aa296310a5` |

[只读核验工具](../../clients/radish.flutter/tool/check-macos-candidate.mjs)按相对路径排序，纳入文件类型与模式、文件内容摘要及符号链接指向。每个 Mach-O 分别核验架构和最低系统版本，检查 URL scheme、版本、原生资产引用、签名及关键权限。解压后的摘要与构建目录一致，传入错误摘要时检查失败。

在仓库根目录检查 ZIP 并验证指定临时目录中已解包的 `Radish.app`。以下命令不会启动应用。

```bash
shasum -a 256 artifacts/native-connection/Radish-26.8.2-macos-local-5b8a90d92baa.zip
node Clients/radish.flutter/tool/check-macos-candidate.mjs Release \
  5b8a90d92baa274f71a6208605294d3cca4e3141488957d9852f78aa296310a5 \
  "$CANDIDATE_DIR/Radish.app"
```

## 编译与验证

- SDK 支持的最低部署目标为 12.0。实际用 12.0 构建后，Flutter 的原生资产清单包含 `objective_c.framework`，其两个架构的 Mach-O 均标明 13.0。Flutter 3.44.0 的 `isolated/native_assets/macos/native_assets.dart` 固定 `targetMacOSVersion = 13`，`objective_c 9.5.0` 按该值编译。经确认将[应用下限](../features/flutter-native-product-ui-design.md#macos-build-compatibility)设为 13.0，独立的测试目标设为 14.0。12.0 的中间产物未选作候选。
- Xcode 27.2 的 `lipo <文件> -verify_arch arm64 x86_64` 报输入文件数量异常，调换两个架构的顺序也失败。同一个引擎文件分别校验两个架构均成功。[项目脚本](../../clients/radish.flutter/macos/Flutter/BuildTools/lipo)只在 Flutter prepare 和 assemble 命令中生效，逐个调用 Xcode 的工具，未修改 SDK。双架构顺序、任一架构缺失、单架构调用和合并操作均已用编译出的对象文件验证。
- Debug 为本机 arm64。Release 的主程序、App、FlutterMacOS 和 objective_c 三个框架均含 arm64 与 x86_64。构建过程中 Flutter 曾提示两个原生资产命名不同。已逐项核对最终清单，两个架构均指向实际存在的 `objective_c.framework/objective_c`，对应切片和签名均通过。
- 两种配置的 `codesign --verify --strict --deep --all-architectures` 均通过，保留 App Sandbox 和出站网络权限。Release 未启用 JIT 或监听权限，仍带本地调试权限 `get-task-allow`。本机 ad-hoc 包只供联验，未做 Developer ID、公证、macOS 13 实机或 Intel Mac 运行验收。
- 本机执行字体缓存检查、`flutter build macos --debug --no-pub`、`flutter build macos --release --no-pub` 与 `xcodebuild build-for-testing`，不再临时覆写最低系统版本。用 `swiftc` 仅编译回调解析与测试源码，独立 `xcrun xctest` 运行 6 项全部通过，未启动应用测试宿主。
- .NET SDK 10.0.300 使用 `dotnet build --no-restore --disable-build-servers -p:UseSharedCompilation=false` 编译 DbMigrate、Auth、Api、Gateway，四项均为零错误、零警告。没有运行任何宿主或数据库命令。
- `flutter analyze --no-pub` 无问题。使用 `flutter test --no-pub` 运行 `native_instance_discovery_test.dart`、`instance_auth_test.dart`、`instance_follow_ups_test.dart`、`platform_services_test.dart`，共 75 项通过。包含两个模拟实例间的认证与切换，真实系统浏览器、钥匙串和业务写入仍待联验。

## 下轮拟用的两套实例

以下值仅用于本机隔离验收，未写入常规配置。当前六个回环端口未见 TCP 监听，启动前复核占用。发现记录固定使用下表的两个公开测试 UUID，重启不得换号。

| 项目 | A | B |
| --- | --- | --- |
| Gateway 与公开 origin | `https://localhost:5000` | `https://localhost:5500` |
| API | `http://localhost:5100` | `http://localhost:5510` |
| Auth | `http://localhost:5200` | `http://localhost:5520` |
| `NativeConnection__InstanceId` | `0bb9484a-a503-4de4-acf5-3f01d4279424` | `6508d458-9e71-4dda-9337-5347dfc9725b` |
| `voIssuer` 与回调 `iss` | `https://localhost:5000/` | `https://localhost:5500/` |

1. 在新建的本轮专用临时根下为 A、B 分别准备隔离的宿主目录。保留各自的 `Radish.slnx` 根标记和共享配置，排除已有 `appsettings.Local.json`。[运行路径](../../src/Radish.Common/CoreTool/AppPathTool.cs)以程序集上级的解决方案根为准，单改工作目录不能隔离数据。确认 Main、Log、Message、Chat、OpenIddict 和 Hangfire 的 SQLite 路径、文件存储、日志、Data Protection 密钥均在各自临时根内，禁用共享 Redis。只对新临时目录执行 [DbMigrate](../../src/Radish.DbMigrate/Program.cs) 的 `apply` 和 `doctor`。
2. 各站设置 `ASPNETCORE_URLS` 绑定表中回环地址。各自的 `RADISH_PUBLIC_URL`、`OpenIddict__Server__Issuer`、`GatewayService__PublicUrl` 对齐公开 origin。同步覆盖 [Gateway](../../src/Radish.Gateway/appsettings.json) 的 `DownstreamServices` 及 `ReverseProxy__Clusters__apiCluster__Destinations__api__Address`、`ReverseProxy__Clusters__authCluster__Destinations__auth__Address`。不把未启用的前端或 Console 转发到已有开发进程。
3. [API 验签模式](../../src/Radish.Api/HealthChecks/ApiJwtRuntimeProfile.cs)由 `RADISH_PUBLIC_URL` 控制。未配置时开发模式会指向固定的 `localhost:5200`。每站准备独立的临时签名和加密证书，`OpenIddict__Encryption__UseDevelopmentKeys=false`，API 仅使用本站对应签名证书。不要让两站共用仓库的开发签名密钥。口令仅注入本轮进程，不记入命令留痕。
4. 本机已有有效 localhost HTTPS 开发证书。对匹配的公开证书用 `security verify-cert -L -p ssl -n localhost` 本地核验通过，未修改信任设置。启动后仍须从实际 Gateway 检查 TLS、发现响应、issuer、OIDC 元数据、登录回调以及服务归属。异常时不发送登录凭据。
5. 两站端口不同但浏览器 Cookie 的作用域不区分端口。[Auth](../../src/Radish.Auth/Program.cs) 的登录和防伪 Cookie 使用固定名称。只使用本次专用、可隔离的浏览器环境，核对系统浏览器实际落入的上下文。换站前结束本站登录并核对残留，无法与已有用户会话隔离时暂停登录，不清除用户浏览器数据。

## 运行与清理边界

- 另行确认启动命令、端口、应用与浏览器、临时目录、证书、写入及清理范围。计划每站运行一次 `dotnet Radish.DbMigrate.dll apply` 并执行 `doctor`，再以独立进程运行 `dotnet Radish.Auth.dll`、`dotnet Radish.Api.dll` 和 `dotnet Radish.Gateway.dll`。不使用会连接工作区数据库的默认组合启动脚本。
- 启动前记录测试范围内的 URL scheme 注册和偏好状态，只确认活动钥匙串项是否存在，不读取或导出用户凭据。若有既存登录记录，先隔离测试用户环境。使用同一份已核验的应用完成 A → B → A 和完整退出后的冷启动，不使用 `flutter run` 或 `attach`。
- 为两站准备相同用户 ID 和相同帖子 ID、内容标记不同的临时数据，先核对实际 ID。分别登录、读取、参与、查看通知与最近访问、退出并验证恢复。检查延迟回调、未发布草稿、未决写入、身份变化及不可达时的恢复页。留证只记站点、结果和非敏感标识，不记录授权码、回调参数、Cookie 或令牌。
- 完成或中止均只停止本轮进程并复核六个端口，注销本轮临时注册，恢复原偏好和浏览器环境，清理本轮创建的活动登录项、临时库、密钥、日志、上传与解包目录。保留既有开发数据、旧版钥匙串记录和已封存的验收包。
