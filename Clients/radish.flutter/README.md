# Radish Flutter

`radish.flutter` 是 Radish Flutter Native 原生安装包产品线的仓库落点，现有实现起源于 `Phase 2-3 Flutter 客户端 MVP`。

当前已建立 Android、iOS 与 macOS 平台工程；Android 新版 UI 已按项目所有者裁决以双 AVD 形成 `Android UI AVD RC Go`，真机验收转为分发前后置门禁。iOS P7-B 平台基座已关闭，[P7-C Simulator runtime acceptance](../../Docs/records/f4-flutter-native-p7c-ios-simulator-runtime-acceptance-closure-2026-08-31.md)也已使用同一 ad-hoc 候选在 iPhone compact 与 iPad medium / expanded 给出 `Simulator Go`。[P7-D readiness](../../Docs/records/f4-flutter-native-p7d-ios-device-signing-distribution-readiness-2026-09-01.md)后，[项目所有者已将近期目标限制为 Internal TestFlight](../../Docs/records/f4-flutter-native-p7d-internal-testflight-owner-scope-2026-09-01.md)；[P7-D1 implementation](../../Docs/records/f4-flutter-native-p7d1-internal-testflight-minimal-readiness-implementation-2026-09-01.md)已关闭仓库门禁，但项目所有者当前没有 Apple Developer Program 付费会员或可测试真机，[P7-D2 / D3 已暂缓](../../Docs/records/f4-flutter-native-p7d2-d3-external-prerequisite-deferral-2026-09-01.md)。[P8-A desktop readiness](../../Docs/records/f4-flutter-native-p8a-desktop-platform-readiness-2026-09-05.md)确认 desktop 共同阻断后，[P8-B macOS readiness](../../Docs/records/f4-flutter-native-p8b-macos-platform-foundation-readiness-2026-09-05.md)冻结了两批边界，[P8-B1 platform foundation](../../Docs/records/f4-flutter-native-p8b1-macos-platform-foundation-implementation-2026-09-05.md)现已生成 macOS runner 并落地真实 runtime owner、OIDC、storage、sandbox、品牌身份与单窗口无服务构建；[P8-B2](../../Docs/records/f4-flutter-native-p8b2-macos-local-runtime-acceptance-closure-2026-09-05.md)已完成单实例本地验收。[双实例验收](../../Docs/frontend/client-server-connection-plan.md#dual-instance)已用同一份 Release 跑通两套隔离本地实例。长期产品目标覆盖 Android、iOS、Windows、macOS 与 Linux，采用 mobile-first、desktop stage-gated 的同一自适应 Dart UI；Flutter Web 不进入路线。Tauri 已正式弃用，WebOS `/desktop` 只属于正式 Web 的历史兼容入口。

现有业务链路继续作为产品化基线。[P1 全页面事实审计](../../Docs/records/f4-flutter-native-p1-full-page-fact-audit-2026-08-19.md)、[P2 主题 / 自适应技术基座](../../Docs/records/f4-flutter-native-p2-theme-adaptive-foundation-2026-08-19.md)、[P3 独立代表稿](../../Docs/records/f4-flutter-native-p3-representative-design-2026-08-19.md)、P4-A、[P4-B1–B5 成组静态门禁](../../Docs/records/f4-flutter-native-p4b5-grouped-static-gate-2026-08-23.md)、P5-A、P5-B1–D3 与 [P5-E 成组静态门禁](../../Docs/records/f4-flutter-native-p5e-grouped-static-gate-implementation-2026-08-27.md)已完成主题、页面族、状态 owner 与三档 surface；P6-A / B 完成 Android 候选装配与双 AVD 运行态。[P6 Android AVD 门禁裁决](../../Docs/records/f4-flutter-native-p6-android-avd-gate-owner-closure-2026-08-30.md)允许以 `Android UI AVD RC Go` 进入下一阶段，[P7-A iOS readiness](../../Docs/records/f4-flutter-native-p7a-ios-platform-readiness-2026-08-30.md)确认工具链完整；[P7-B platform foundation](../../Docs/records/f4-flutter-native-p7b-ios-platform-foundation-implementation-2026-08-30.md)随后完成平台工程、安全认证存储、非敏感跨平台偏好、Android 幂等迁移与 iOS OIDC callback，并通过 Android / iOS 原生构建门禁。

## 当前范围

- 当前为 Android、iOS 与 macOS 已建立平台基座的原生客户端；macOS 应用最低版本为 13.0，本机双实例主流程已通过，Windows / Linux 在共享 UI 和平台门禁通过后分别产品化
- `discover / forum / docs / profile` 四个高价值入口的首批真实只读页面
- Android / iOS / macOS 通过系统浏览器登录和退出，会话与授权尝试使用 Android Keystore / Apple Keychain 支撑的安全存储。Android 和 macOS 游客最近访问只存内存，登录后按实例和账户分区，登录回跳随本次授权尝试保存。请求前统一处理临近过期 token，同一 token 并发 refresh 合并，首次 `401` 只强制 refresh 后重试一次
- [Android 实例认证与切换](../../Docs/frontend/client-server-connection-plan.md#android-runtime-switch)已通过离线验证。[双 AVD 验收](../../Docs/frontend/client-server-connection-plan.md#android-dual-instance)中专用包完成 A → B → A，原包未通过本机证书校验。升级后须重登，使用独立的 `radish_auth_v2`，旧数据原地保留。游客可验证、保存并明确启用站点，已登录须先退出。重启仅自动复验已启用站点，失败可重试或重选。无实例归属的外部论坛跳转继续停用。
- macOS [会话恢复](../../Docs/features/flutter-native-product-ui-design.md#macos-session-recovery)会等待必要的刷新和保存。钥匙串读取超过 10 秒可选择游客模式，系统读取结束前无法登录或切站。窗口已在前台也能收到回调通知。
- Native OIDC authorization attempt 自打开系统浏览器起有效 `15` 分钟，以覆盖系统浏览器交互、开发证书确认与 Activity / Flutter owner 重建；state、PKCE、redirect 绑定、超时与重放校验继续 fail closed，并保持一次性消费
- forum feed、forum detail、问答回答、评论分页、子评论分页、评论发布 / 回复、作者编辑帖子正文 / 根评论、作者跳转与 detail 原地登录续接；回答失败重试复用 `forum-answer:` 提交意图 key，评论 / 回复失败重试复用 `forum-comment:` 提交意图 key，帖子 / 评论编辑失败重试复用 `forum-post-edit:` / `forum-comment-edit:` 提交意图 key
- forum detail 轻回应发布后局部体验：输入与服务端统一为最多 `10` 字，发布成功后即时前插到轻回应墙并给出局部成功反馈，发布失败只在轻回应区提示；从轻回应区发起登录后会回到当前轻回应区继续发布
- discover 论坛精选直达：`discover` 中的论坛精选帖子可直接打开原生 forum detail，并按发现页来源返回
- `profile` 我的轻回应回看：已登录态可在我的主页查看最近轻回应、继续加载更多，并回到对应 forum detail
- `profile` 基础资料编辑：展示名、邮箱、年龄与地址通过 `GetMyProfile / UpdateMyProfile` 维护；地址省略或 `null` 保持原值，空字符串清空，非空字符串修剪后保存
- `profile` 最近阅读轻量多条列表：已登录态可在我的主页继续打开最近多条 forum 阅读目标，并从详情返回 profile
- `profile` 最近公开帖子回看：公开主页与我的主页可继续加载更多公开帖子，并回到对应 forum detail
- `profile` 最近公开评论回看：公开主页与我的主页可继续加载更多公开评论，并回到对应 forum detail / 评论上下文
- docs 最近阅读与直达复访：`discover` 文档精选、docs 列表与我的 `profile` 最近文档可打开原生 docs 详情，并按来源返回
- [论坛详情返回保护](../../Docs/features/flutter-native-product-ui-design.md#forum-detail-leave)覆盖根评论、回复、轻回应、回答、正文编辑和根评论编辑。提交期间会阻止返回，失败保留当前页输入。回答提交后按单条回执合并，保留已有回答与采纳状态。
- docs 正文内链跳转：公开文档正文中的 `/docs/:slug`、完整公开 URL、`docs/:slug`、`./:slug` 与普通相对 slug 文档链接会继续打开原生 docs 详情；页内锚点、附件路径和非 docs 链接仍按文本展示
- docs 关键词搜索复访：docs tab 可搜索公开文档，搜索结果继续复用原生列表、分页、刷新与详情打开路径
- leaderboard 公开主页回流：经验榜用户可打开原生公开主页，并通过 Android 返回键回到榜单
- shop 公开商品列表与商品详情：发现页可通过从属上下文入口进入原生公开商城列表，列表项可打开商品详情，并通过 Android 返回键回到原来源；匿名态购买会登录回流，登录态可在详情页查看当前胡萝卜余额并完成单商品购买
- 原生公开详情链接复制：forum detail、docs detail 与 shop detail 展示完整公开链接并支持复制；复制口径为当前 Gateway Base URL 加 Web 公开路由，不接入系统分享 SDK
- 公开主页来源返回：从发现、论坛作者和榜单进入原生公开主页后，Android Back 会回到原来源；公开主页继续打开帖子 / 评论详情并返回后，仍保留原 profile 来源 tab
- 已登录态通知列表展示标题、内容、类型、已读状态和时间，支持单条标记已读。仅携带可用论坛目标的通知能打开帖子并定位评论，打开未读通知前会尝试标为已读。[双站实测](../../Docs/guide/flutter-mobile-handoff.md#通知列表与-forum-回流)中，新产生的帖子评论通知缺少旧列表导航字段，保持只读
- 已登录态账号浏览历史入口：我的页可打开服务端账号完整历史，按 `VoId` 稳定分页并承接公开帖子 / 文档 / 商品详情；Post / Wiki / Product 使用 typed target，设备 Forum / Docs recent shortcut 保持独立；当前不开放清空、删除、筛选或推荐治理
- 已登录态纯文本发帖与帖子正文编辑：论坛页读取顶级分类，登录用户可发布纯文本帖子，成功后刷新列表并打开新帖子详情，详情公开链接使用 `Post.PublicId`；作者帖子正文与根评论编辑消费当前 `voContentRevision`、提交 `expectedContentRevision` 并使用响应 revision 局部更新，失败重试复用原提交意图 key；匿名态从发帖表单提交会登录回流并保留页面存活期间的草稿，发布失败也保留草稿输入并复用 `forum-post:` 提交意图 key；当前不开放富文本、附件、投票、抽奖、草稿箱、分类 / 标签编辑或子评论编辑
- 已登录态问题回答：问题帖详情可展示已有回答，登录用户可发布纯文本回答，成功后局部更新回答区和回答数；匿名态从回答区发起登录会回到当前回答输入上下文，发布失败保留输入并复用 `forum-answer:` 提交意图 key；当前不开放回答采纳、回答编辑、富文本回答、附件回答或问题发帖模式
- 已登录态单商品购买：商品详情支持当前胡萝卜余额读取、购买资格检查、支付口令输入和购买 `1` 件商品，成功后刷新余额并进入订单详情确认结果；匿名态购买会先登录并回到当前商品
- 已登录态商城订单 / 背包入口：我的页可打开订单列表、订单详情和背包，订单详情可按订单 ID 查看扣款流水并进入背包发放确认，背包权益 / 道具可查看来源订单或来源商品；主题权益由壳层外观入口读取并调用既有激活 / 停用契约，其他权益与道具使用仍未开放
- 已登录态胡萝卜资产只读入口：我的页可查看可用余额、冻结余额、累计统计和最近流水；从订单详情进入时保留 `Order #orderId` 筛选上下文；当前不开放转账、打赏、调账或支付操作
- 已登录态经验记录只读入口：我的页可查看等级、当前经验、总经验、升级进度、冻结状态和最近经验流水；当前不开放经验调整、冻结治理或管理员复核
- 四主题 `ThemeData` / `RadishThemeTokens`、内置偏好持久化、Shop 主题权益激活 / 停用、账号隔离与 reduced-motion 基线
- compact `<600`、medium `600–1023`、expanded `>=1024` 的统一 Shell，桌面键盘可用 `Ctrl/Cmd + 1..5` 切换主入口
- 与现有 Web / API 契约一致的复用边界
- Android 模拟器经 Gateway `https://localhost:5000` 的最小联调入口

## 当前不含

- iOS 真机、Apple Team、正式签名、provisioning、archive、更新与分发门禁；macOS 官方端点交付、正式签名 / 公证 / 安装器 / 分发；Windows / Linux 平台工程
- 聊天、完整通知中心、完整商城工作台、完整资产中心、完整创作器、购物车、退款、除主题选择外的权益使用、道具使用、回答采纳、编辑治理
- “移动版 WebOS”

## 公开路由与链接口径

Flutter 原生详情不定义 Flutter 专属公开 URL。forum detail、docs detail 与 shop detail 展示和复制的公开链接统一由当前实例的 Gateway 地址 加 Web 公开路由组成：

- forum detail：仅当帖子返回 `Post.PublicId` 时生成 `/forum/post/:publicId` 公开复制链接；旧 `postId` 仍可作为打开兼容 fallback，但不作为分享地址展示
- docs detail：使用 `/docs/:slug`；16 位以上纯数字旧 long slug 只承担兼容打开能力，不生成公开复制链接
- shop detail：使用 `/shop/product/:productId`

复制链接不携带来源 tab、目标评论、内部 handoff、`radish://` deep link 或 API 地址。当前只提供完整链接展示和剪贴板复制，不接系统分享 SDK、海报生成或分享统计。

原生 docs 正文内链只承接公开文档阅读：`/docs/:slug`、完整公开 URL、`docs/:slug`、`./:slug` 与普通相对 slug 会继续打开原生 docs detail；页内锚点、附件路径和非 docs 链接按文本展示，不扩外部浏览器跳转或附件治理。

## API 响应契约

Flutter 不引入移动端专属 BFF，`HttpRadishApiClient` 直接消费 Gateway/API 返回的 Radish 响应信封。

- 成功响应需要可读取 `isSuccess / IsSuccess / success / Success` 和 `responseData / ResponseData / data / Data`。
- HTTP `401 / 403 / 404 / 5xx`、空响应、非 JSON 响应和缺少成功标记的 2xx JSON 会被转成 `RadishApiClientException`。
- 携带 bearer token 的请求通过单一 session resolver 处理续签；不得在业务 Repository 内各自 refresh，也不得对 `401` 无限重试。
- 页面应把异常展示在当前任务区域，例如购买面板、余额区、订单详情刷新区或背包来源区，并保留已加载内容、来源返回和登录恢复上下文。

## 目录概览

```text
Clients/radish.flutter/
├── android/
├── ios/
├── macos/
├── lib/
│   ├── app/
│   ├── core/
│   ├── features/
│   └── shared/
├── test/
├── analysis_options.yaml
├── pubspec.yaml
└── .gitignore
```

## 后续接线顺序

1. `P1` 全页面事实审计已完成：页面唯一归属、状态与错误边界、compact / medium / expanded 结构和 R1 / R2 / R3 继承见[审计记录](../../Docs/records/f4-flutter-native-p1-full-page-fact-audit-2026-08-19.md)
2. `P2` 技术基座已完成：四主题、权益 owner、偏好持久化、Adaptive Shell 与两个代表页见 [P2 实现记录](../../Docs/records/f4-flutter-native-p2-theme-adaptive-foundation-2026-08-19.md)
3. `P3` 代表设计已确认：独立 Flutter 设计源已冻结 typography、共享组件密度、四主题视觉和 Discover / Forum Detail compact / expanded 代表稿
4. `P4-A / P4-B1–B5` 已完成 readiness、Theme / Shared、Web-Family Adaptive Shell、统一公开 Discover cursor 流、Forum Detail 代表页与成组静态门禁
5. `P5-A / P5-B1 / P5-B2 / P5-C1 / P5-C2 / P5-C3 / P5-D1 / P5-D2 / P5-D3 / P5-E` 已完成拆批、页面族与成组静态门禁
6. `P6 Android UI RC readiness / P6-A 本地候选装配 / P6-B AVD 运行态` 已完成；最终 APK SHA-256 为 `b08d0f5e0aea5d873bf61018e1ba8c1b654971fa94567e40343c9396fb2cc174`，项目所有者已裁决双 AVD 足以进入下一阶段，P6-C 真机转为 Android 分发前门禁
7. `P7-A iOS platform readiness` 与 `P7-B iOS platform foundation` 已完成；`ios/`、安全认证存储、非敏感跨平台偏好、Android 幂等迁移、iOS OIDC callback 与显式平台选择均已落地，Android JVM / Debug APK、iOS 无签名 Simulator build 与 RunnerTests build-for-testing 已通过
8. `P7-C Simulator runtime acceptance` 已关闭；同一 source `ff54b12d`、`26.8.2+1`、Runner SHA-256 `2fd300a8…3fce52356` 的 ad-hoc 候选已通过 iPhone compact 与 iPad medium / expanded 的 OIDC 冷回调、Keychain / preferences、TLS、旋转、真实输入、四主题和 fail-closed 矩阵，详见 [P7-C 关闭记录](../../Docs/records/f4-flutter-native-p7c-ios-simulator-runtime-acceptance-closure-2026-08-31.md)
9. `P7-D iOS 真机、签名与分发 readiness` 已完成；项目所有者随后确认近期只使用 Internal TestFlight，不开放 external tester、public link、App Review 或 App Store
10. `P7-D1 Internal TestFlight minimal readiness` 已实施关闭：生产 `https://radishx.com` 经批准临时作为唯一 Gateway，版本控制 define、distribution fail-closed、repository preflight、privacy inventory 与 iOS Release `--no-codesign` 通过
11. 项目所有者当前没有 Apple Developer Program 付费会员或可测试真机，P7-D2 development-signed 真机与 P7-D3 TestFlight Internal Only 暂缓；项目所有者随后确认转入 P8 desktop readiness，账号删除、完整 Flutter UGC、StoreKit 与商店 metadata 继续后置 D4
12. `P8-A desktop platform readiness` 已关闭：macOS 本机工具链完整，Windows11 ARM64 日常 VM 尚缺 Flutter / Dart、CMake / Ninja / clang-cl 与 Visual Studio C++ Desktop workload，CleanBase 未启动；Debian VM 待实时工具链审计。当前 desktop 仍为 `unsupported` 内存壳
13. `P8-B macOS local platform foundation readiness` 已关闭：冻结 `com.radish.client`、当时的 macOS 工程下限、品牌 AppIcon、单窗口、MethodChannel OIDC、Keychain / preferences、App Sandbox entitlement 与 B1 无服务构建 / B2 本地运行边界
14. `P8-B1 macOS platform foundation` 已关闭：`macos/`、显式平台选择、真实持久化 / auth owner、原生 OIDC callback、品牌身份、窗口和 Debug / Release 构建已落地；P8-B2 已完成单实例本机运行验收

## 首次构建前准备

首次签出或清理 Serif 字体缓存后，在 `Clients/radish.flutter` 使用 Node.js 24+ 准备字体，再执行 `flutter run`、`flutter test` 或 `flutter build`。

```bash
node tool/prepare-serif-font.mjs
```

该命令会复用通过 SHA-256 校验的本地文件。离线环境可导入已备份的同一版本 TTF，再正常构建。[字体来源与离线导入](assets/fonts/noto/README.md#构建前准备)

## Flutter 环境切换

Android 和 macOS 从游客菜单验证、保存并确认启用服务器。保存候选不会切换。已有启用记录时启动前重新验证，失败时可重试或重选。首次使用构建服务器时，如需登录，须在 Auth [配置实例 UUID](../../Docs/guide/configuration.md#native-discovery)，并使用客户端与系统浏览器都信任的 HTTPS 入口。未启用发现时可作为游客访问构建服务器。其他平台及没有启用记录时沿用构建配置，缺省开发入口如下。

```text
https://localhost:5000
```

构建或运行时可通过 `--dart-define` 指定目标环境。当前保持 API / Auth / Gateway 同源，默认从 `RADISH_GATEWAY_BASE_URL` 派生。Android 和 macOS 启用其他站点后使用该站点经复验的 HTTPS origin。development 缺省保留本机入口；testing / production 必须显式提供合法 HTTPS origin，对缺失、非法、loopback / IP、保留示例域名或本地证书 opt-in fail closed。

可用参数：

- `RADISH_ENVIRONMENT`：环境名称，默认 `development`，常用值为 `development` / `testing` / `production`
- `RADISH_GATEWAY_BASE_URL`：Gateway 基址；development 可使用 HTTP(S)，testing / production 只能使用无 path / query / fragment 的 HTTPS origin
- `RADISH_ALLOW_LOCAL_DEVELOPMENT_CERTIFICATES`：是否允许本机开发证书，默认仅 Android + `localhost` Gateway 自动开启；iOS / macOS 必须显式传入 `true`，仅对 loopback Gateway 的开发请求生效。Android 和 macOS 的实例发现、实例认证、换码、刷新及带令牌请求均不使用此例外

本机 Android 开发态示例：

```powershell
node tool/prepare-serif-font.mjs
flutter run --dart-define=RADISH_ENVIRONMENT=development --dart-define=RADISH_GATEWAY_BASE_URL=https://localhost:5000
```

Internal TestFlight 仓库 preflight（在仓库根目录执行）：

```bash
npm run check:flutter-ios-internal-testflight
```

当前经批准的 Internal TestFlight 无签名 Release 编译验证：

```bash
cd Clients/radish.flutter
node tool/prepare-serif-font.mjs
flutter build ios --release --no-codesign \
  --dart-define-from-file=config/internal-testflight.json
```

`config/internal-testflight.json` 当前固定 `testing + https://radishx.com + local cert=false`。该 Gateway 是经项目所有者批准临时复用的生产入口，不代表已经建立 testing 数据隔离；真实写入必须使用专用账号、可定位标记、原始值记录和精确清理。上述命令只生成不可安装、不可分发的无签名编译结果；signed archive、IPA、validation 与 upload 属于 D3 独立授权。

## 平台目录说明

Android、iOS 与 macOS 平台目录已经生成。macOS 本机 ad-hoc 构建使用非同步的加密登录 Keychain，正式签名时再复核 Data Protection Keychain。Windows / Linux 仍为 `unsupported` 内存壳，平台进度以[原生专题](../../Docs/features/flutter-native-product-ui-design.md)为准。

## macOS 原生构建验证

应用最低系统版本为 macOS 13.0，RunnerTests 为 14.0。依赖已就绪时可在不启动应用的情况下核验本机 Debug、双架构 Release 和测试包编译。[构建边界](../../Docs/features/flutter-native-product-ui-design.md#macos-build-compatibility)

```bash
cd Clients/radish.flutter
node tool/prepare-serif-font.mjs --verify
node --test tool/macos-lipo.test.mjs
flutter build macos --debug --no-pub
node tool/check-macos-candidate.mjs Debug
xcodebuild build-for-testing \
  -workspace macos/Runner.xcworkspace \
  -scheme Runner \
  -configuration Debug \
  -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath build/native-checks/macos \
  -disableAutomaticPackageResolution -skipPackageUpdates \
  CODE_SIGNING_ALLOWED=NO
flutter build macos --release --no-pub
node tool/check-macos-candidate.mjs Release
```

以上命令不执行测试宿主。独立回调测试和候选摘要核对见[第五批准备记录](../../Docs/records/f4-flutter-native-macos-dual-instance-preparation-2026-12-12.md)。系统浏览器、钥匙串和两站实测见[运行记录](../../Docs/records/f4-flutter-native-macos-dual-instance-runtime-2026-12-12.md)。本机 ad-hoc 签名不构成 Developer ID、公证、安装器或分发证据。

修改 macOS 壳层、OIDC callback、安全存储、entitlements 或插件接线后，完整原生回归仍需运行 RunnerTests。取得应用启动授权后，在 `Clients/radish.flutter` 下执行宿主测试。

```bash
xcodebuild test \
  -workspace macos/Runner.xcworkspace \
  -scheme Runner \
  -configuration Debug \
  -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath build/native-checks/macos \
  -disableAutomaticPackageResolution -skipPackageUpdates \
  CODE_SIGNING_ALLOWED=NO
```

## iOS 原生构建验证

修改 iOS 壳层、OIDC callback、安全存储、entitlements 或插件接线后，至少执行无签名 Simulator build 与 RunnerTests build-for-testing：

```bash
cd Clients/radish.flutter
node tool/prepare-serif-font.mjs
flutter build ios --simulator --debug --no-codesign

cd ios
xcodebuild build-for-testing -quiet \
  -project Runner.xcodeproj \
  -scheme Runner \
  -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO
```

这两项只验证编译、插件与原生测试接线，不会启动服务或 Simulator。`--no-codesign` 产物不能用于验证 Simulator Keychain；P7-C 真实运行候选保留了 Xcode 默认 ad-hoc Simulator 签名，且没有 Apple Team。P7-D1 分发合规能力门禁已关闭；Apple Team、开发 / 分发证书、provisioning、真机与分发属于 P7-D2–D4，仍不进入仓库默认构建配置。项目所有者当前没有付费会员或可测试真机，D2 / D3 暂缓；不得用新的 Simulator 轮次改写该外部前置结论。

## Android 模拟器联调

Flutter Android 开发态通过 Gateway 访问后端。默认构建入口如下，实际端口以当前站点为准。

```text
https://localhost:5000
```

在 Android 模拟器中，`localhost` 默认指向模拟器自身。为保持 Gateway 本地开发证书的 `localhost` 主机名不漂移，启动应用前需要先建立 ADB 反向端口映射：

```powershell
adb reverse tcp:5000 tcp:5000
```

如果当前终端找不到 `adb`，使用 Android SDK 的完整路径执行，例如：

```powershell
D:\MyKits\android\platform-tools\adb.exe reverse tcp:5000 tcp:5000
```

不要把 Flutter 默认开发入口改成 `https://10.0.2.2:5000`。该地址虽然能指向宿主机，但会让请求主机名从 `localhost` 变成 `10.0.2.2`，与本地 Gateway 开发 HTTPS 证书不一致，容易在 TLS 握手阶段出现 `HandshakeException`。

[双实例验收记录](../../Docs/records/f4-flutter-native-android-dual-instance-2026-12-17.md)提供[候选核验脚本](tool/check-android-candidate.mjs)的使用示例。端口转发只解决连通性。登录时请分别检查原生发现、Flutter 和系统浏览器的 HTTPS 信任。

## Android release 签名配置

Android MVP RC 构建当前允许在未配置正式签名时回落到 debug signing，以便本地继续执行：

```powershell
node tool/prepare-serif-font.mjs
flutter build apk --release
```

正式分发前，需要在 `Clients/radish.flutter/android/` 下复制示例配置：

```powershell
Copy-Item key.properties.example key.properties
```

并填写真实签名信息：

```properties
storeFile=upload-keystore.jks
storePassword=<keystore-password>
keyAlias=<key-alias>
keyPassword=<key-password>
```

`storeFile` 路径相对 `Clients/radish.flutter/android/` 解析。真实 `key.properties`、`.jks` 与 `.keystore` 文件不得提交到仓库。

一旦 `key.properties` 存在，Gradle 会要求字段完整、不能使用示例占位值，并确认 `storeFile` 指向的 keystore 文件存在。仅检查签名材料是否已具备外部分发前置条件时，执行：

```powershell
cd android
$env:JAVA_HOME='D:\Program Files\JetBrains\Android Studio\jbr'
.\gradlew.bat :app:checkReleaseSigningConfig
```

若暂未准备正式签名材料，请不要保留半成品 `key.properties`；删除该文件后，本地 `flutter build apk --release` 会继续回落到 debug signing。

## Android 真机人工验证 checklist

当前 Android MVP 人工验证只覆盖已经具备真实入口、真实数据或可稳定手工触发的链路。已登录态当前具备通知列表、账号浏览历史、纯文本发帖、单商品购买、商城订单 / 背包、胡萝卜资产和经验记录入口，可用于验证移动端登录态承接与来源返回。论坛通知回流须同时核对真实生产者和列表响应，当前 `PostCommented` 的详情跳转尚未通过。

第十五批至第十七批已完成 `discover / forum / docs / profile` 主 tab 的刷新体验一致性收口。开发阶段可优先使用 Android Studio 模拟器 / AVD 做功能验证；若需要验证刷新失败局部提示，可在已有内容成功加载后临时断开 Gateway 或网络再点击刷新。该验证只记录为开发阶段人工检查，不替代正式 release 包发布前的真机 APK 安装验收。

前置条件：

- 后端宿主、Gateway 与 Auth 已由人工按项目启动命令启动；不要由 AI 直接执行 `dotnet run` 或 `npm run dev`
- Android 设备能访问当前 Gateway。模拟器访问宿主机 `localhost` 时为该设备映射实际端口，默认示例为 `adb reverse tcp:5000 tcp:5000`。多台设备并用时指定设备序列号
- 当前站点已开启[原生实例发现](../../Docs/guide/configuration.md#native-discovery)，Flutter 与系统浏览器均信任其 HTTPS 证书。确认当前服务器后，测试账号可完成浏览器 OIDC 登录，并能从 `radish://oidc/callback` 回到应用
- 当前环境中至少存在可公开读取的 forum 帖子；评论链路验证需要选择一条已有根评论或子评论的帖子；轻回应验证需要选择一条可发布轻回应的帖子
- 若验证通知回流，需要使用另一个账号在 Web / 桌面端评论或回复目标用户的帖子 / 评论，确保接收账号产生一条 forum 相关通知；系统等不可跳通知只需确认保持只读展示

建议按以下顺序验收：

1. 启动应用，确认启动恢复 gate 后进入匿名态或已恢复会话态，壳层状态条不溢出
2. 进入 `discover / docs / profile`，确认首批真实只读内容可读取，基础跳转可返回原 tab
3. 在 discover 已有摘要时点击“刷新发现”，确认刷新中仍展示上次可用摘要；若刷新失败，应只显示“刷新发现失败”局部提示，不切到整页错误
4. 从 discover 点击“进入论坛”，确认可切到论坛列表；按 Android 返回键应先回到 discover，而不是退出到桌面
5. 从 discover 点击“进入文档”，确认可切到文档列表；按 Android 返回键应先回到 discover，而不是退出到桌面
6. 从 discover 的论坛精选帖子点击“打开帖子”，确认进入原生 forum detail，返回后仍回到 discover
7. 进入 docs，确认关键词搜索、分页、刷新与清除搜索可用；已有文档列表刷新时应保留旧列表，刷新失败只显示“刷新文档失败”局部提示；从搜索结果打开文档详情后，返回仍保留搜索列表上下文
8. 在 docs 详情正文中点击 `/docs/:slug`、完整公开 URL、`docs/:slug`、`./:slug` 或普通相对 slug 文档链接，确认会打开原生 docs 详情；页内锚点、附件路径和非 docs 链接应保持文本展示；从 docs 列表内联详情进入时应切换当前详情，从 discover / profile 来源详情进入时应 push 新详情并可逐层返回
9. 在根层按 Android 返回键回到桌面，再点桌面图标打开应用，确认应用恢复到 Flutter 页面而不是卡在原生启动页
10. 进入 forum feed，确认 `latest / hottest`、分页加载、空态或错误态文案正常；已有帖子列表刷新时应保留旧列表，刷新失败只显示“刷新论坛失败”局部提示
11. 从 forum feed 打开帖子详情，确认正文、作者、分类、时间与基础统计可读，原生返回正常
12. 在帖子详情读取评论区，确认根评论分页、子评论展开、评论作者跳转公开 profile 可用；没有评论时应显示明确空态
13. 已登录态在帖子详情发布一条根评论，确认不刷新正文或轻回应，新评论前插到评论区并出现局部成功提示；发布失败时应只在评论输入区提示
14. 已登录态从根评论或子评论点击回复，确认回复输入区显示目标用户与内容快照，提交后对应根评论回复数与子评论列表局部更新
15. 在问题帖详情确认回答区位于正文之后、轻回应之前；匿名态可读取已有回答；已登录态发布纯文本回答后应局部更新回答区和回答数，发布失败应只在回答输入区提示并复用失败重试 key
16. 在帖子详情确认轻回应位于回答区之后、评论区之前；匿名态可读取最近轻回应；已登录态发布一句轻回应后应保持当前位置，不刷新正文、回答或评论，新轻回应应显示在轻回应墙顶部并出现局部成功提示
17. 匿名态在帖子详情发起登录，取消登录后应出现显式提示；重试登录成功后应回到原帖子上下文，并可继续发布回答、轻回应或评论
18. 进入 profile，确认最近 forum 阅读、最近文档、公开主页复访、商城订单 / 背包、胡萝卜资产和经验记录入口是正式用户文案，可回到对应详情、公开主页或只读列表；已有公开资料刷新时应保留公开资料、公开帖子、公开评论、我的轻回应与复访区块，刷新失败只显示“刷新资料失败”局部提示
19. 在我的 profile 中确认“最近阅读”展示最近多条 forum 阅读上下文；重复打开同一帖子或评论应前置并去重；点击任意条目应回到对应帖子详情，返回后仍留在 profile
20. 在 profile 中确认“最近公开帖子”可继续加载更多；点击任意帖子应回到对应帖子详情
21. 在 profile 中确认“最近公开评论”可继续加载更多；点击任意评论应回到对应帖子，并自动定位到目标根评论或子评论位置，而不是停在帖子顶部
22. 在我的 profile 中确认“我的轻回应”只在已登录我的主页展示，公开主页不展示；若有多页轻回应，可继续加载更多；点击任意条目应回到对应帖子详情
23. 已登录态执行退出，确认浏览器登出回调后回到匿名态，后续重新进入 profile 或 detail 登录入口仍可用
24. 接收账号登录 Flutter 后，确认壳层出现通知入口；点击后应展示最近站内通知，选择 forum 通知可打开对应帖子，并在通知包含 `commentId` 时落到目标评论上下文；系统等不可跳通知保持只读展示
25. 在通知列表中标记单条未读通知为已读，确认该条状态局部更新；失败时保留未读状态并显示错误；打开未读 forum 通知时，标记已读失败也不应阻断详情打开
26. 在我的 profile 中打开“查看最近访问”，确认公开帖子 / 文档 / 商品记录可打开对应详情，forum / docs 优先展示公开路径，空态 / 错误态 / 刷新 / 加载更多和返回 profile 正常
27. 在 forum 页发布一条纯文本帖子，确认分类、标题、正文和标签校验生效，成功后刷新列表并打开新帖子详情；详情公开链接应使用 `Post.PublicId`，发布失败应保留当前输入
28. 在商品详情购买 `1` 件商品，确认匿名态会登录回流，登录态会展示当前余额、先检查购买资格、要求支付口令，成功后刷新余额并进入订单详情；余额读取失败、余额不足、支付口令失败或接口失败应展示明确错误
29. 在我的 profile 中打开“查看商城订单”和“查看背包”，确认订单详情、背包来源订单 / 商品可按来源返回；订单详情扣款流水入口按订单 ID 筛选，背包发放确认可返回订单详情，不出现取消订单、退款、权益激活或道具使用入口
30. 在我的 profile 中打开“查看胡萝卜资产”，确认余额概要、累计统计、最近流水、空态 / 错误态和返回 profile 正常；从订单详情进入时应保留 `Order #orderId` 筛选上下文，不出现转账、打赏、调账或支付入口
31. 在我的 profile 中打开“查看经验记录”，确认等级概要、升级进度、冻结状态、最近流水、空态 / 错误态和返回 profile 正常，不出现经验调整、冻结治理或管理员复核入口
32. 关闭并重启应用，核对已启用实例、会话及当前账户的最近访问。已启用站点复验失败应停在恢复页，提供重试或重选。原站恢复后核对仍有效的会话，退出后游客不得看到前一账户的记录

MVP 历史结果（P1–P5 前证据，不直接继承为新版 UI RC）：

- Android 真机已确认 forum notification 回到 forum detail / 评论上下文逻辑正常
- Android release APK 已完成一轮真机安装与本机 Gateway 联调复核，登录、基础读取与样式显示均正常
- Android release 包身份当前为 `com.radish.client` / `Radish`
- 第三批中文文案、个人复访入口与轻回应发布已完成一轮 Android 真机复核，真实 Gateway 下确认正常
- 本轮复核发现并修复同一帖子详情返回列表后无法再次打开的问题；当前已补 `forum_page_test.dart` 定向回归测试
- 第六批“forum detail 轻回应发布后局部体验补强”已完成代码、自动化验证与 Android 真机复核：发布成功后不整页刷新，新轻回应即时前插并显示局部成功反馈；发布失败只在轻回应区提示
- P3-8-D “forum detail 轻回应登录回流”已完成代码与自动化验证：匿名态从轻回应区发起登录后，会回到当前帖子轻回应区并提示可继续发布；本轮不扩展完整评论、发帖、点赞或投票能力
- P3-8-D “Flutter 公开商品详情”当前已从只读浏览推进到登录态单商品购买：匿名态购买会登录回流，登录态可检查购买资格、输入支付口令并购买 `1` 件商品，成功后进入订单详情；本轮不扩展完整商城、购物车、退款或权益激活
- P3-8-D “Flutter 登录态通知列表”已完成代码与自动化验证：已登录壳层展示最近站内通知，forum 通知可打开对应帖子 / 评论并返回打开前 tab，系统等不可跳通知只读展示，单条未读通知可显式标记已读，未读 forum 通知打开详情前也会尝试标记已读；本轮不扩展完整通知中心、批量已读、删除、系统推送、聊天通知或商城通知
- P3-8-D “Flutter 登录态商城订单 / 背包入口”已完成代码与自动化验证：我的页可打开订单列表、订单详情和背包，背包来源订单 / 商品可返回原上下文；本轮不扩展取消订单、退款、权益激活或道具使用
- P3-8-D “Flutter 登录态胡萝卜资产只读入口”已完成代码与自动化验证：我的页可查看可用余额、冻结余额、累计统计和最近流水；本轮不扩展转账、打赏、调账或支付
- P3-8-D “Flutter 登录态经验记录只读入口”已完成代码与自动化验证：我的页可查看等级、经验进度、冻结状态和最近经验流水；本轮不扩展经验调整、冻结治理或管理员复核
- P3-8-D “Flutter 论坛详情评论发布与回复”已完成代码与自动化验证：已登录用户可在原生帖子详情发布根评论、回复根评论或子评论，提交后局部更新评论区，失败只在评论输入区提示；P3-10 后续治理已补 `clientSubmissionId` 失败重试复用；当前已补作者根评论编辑与 `forum-comment-edit:` 失败重试复用；本轮不扩展子评论编辑、点赞、投票、审核治理或富文本评论
- P3-10 “Flutter 问答回答承接”已完成代码与自动化验证：问题帖详情展示回答区，登录态用户可发布纯文本回答，提交成功局部更新回答区，失败重试复用 `forum-answer:` 提交意图 key；本轮不扩展回答采纳、回答编辑、富文本回答、附件回答或问题发帖模式
- P3-8-D “Flutter 论坛评论登录回流与来源回归”已完成代码与自动化验证：匿名态从评论区发起登录后会回到当前评论输入区；从公开主页评论上下文进入详情并回复后，Android Back 仍返回公开主页来源
- P3-8-D “Flutter 公开商城列表入口”已完成代码与自动化验证：发现页可进入公开商城列表，列表项可打开商品详情并返回商城列表；购买能力仅在登录态商品详情内承接，不在列表页扩展购物车、订单或背包入口
- P3-8-D “Flutter 原生公开详情分享入口”已完成代码与自动化验证：forum detail、docs detail 与 shop detail 支持完整公开链接展示和复制；本轮不扩展系统分享 SDK
- P3-8-D “Flutter 原生公开文档阅读链路”已完成代码与自动化验证：只读 Markdown 阅读器可识别 Web 公开路由、完整公开 URL 与相对文档链接并打开原生 docs detail；非 docs 链接继续按文本展示
- P3-8-D “Flutter 登录态最近访问”已完成代码与自动化验证：我的页可打开最近访问列表，公开帖子 / 文档 / 商品记录可回到对应原生详情，forum / docs 优先使用公开标识打开和展示路径；本轮不扩展清空、删除、推荐系统或完整浏览历史治理
- P3-8-D “Flutter 纯文本发帖”已完成代码与自动化验证：论坛页读取顶级分类，登录态用户可发布纯文本帖子，成功后刷新列表并打开新帖子；P3-10 后续治理已补 `clientSubmissionId` 失败重试复用；当前已补作者帖子正文编辑与 `forum-post-edit:` 失败重试复用；本轮不扩展富文本、附件、投票、抽奖、草稿箱、分类 / 标签编辑或回答编辑
- 第四批“我的轻回应回看”及分页复访已完成代码、自动化验证与 Android 真机复核，真实 Gateway 下确认正常
- 第四批“最近阅读上下文”已接入我的 profile，并已完成代码、自动化验证与 Android 真机复核：第四批只承载最近一次 forum 阅读目标
- 第五批“profile 最近阅读轻量多条列表”已完成代码、自动化验证与 Android 真机复核：我的 profile 当前可展示最近多条 forum 阅读上下文，Android 本地持久化兼容旧单条记录并按 `postId + commentId` 去重；本轮仍不扩展完整浏览历史中心、删除、清空、同步治理或 docs / forum 混合时间线
- 第四批“最近公开评论回看”分页复访已完成代码、自动化验证与 Android 真机复核；目标评论定位时机修复后，公开评论条目可打开对应帖子并落到目标根评论或子评论位置
- 第四批“最近公开帖子回看”分页复访已完成代码、自动化验证与 Android 真机复核；最近公开帖子、最近公开评论与我的轻回应三条 profile 复访路线从详情返回后都会回到 profile
- 第四批 docs 最近阅读与直达复访已完成代码、自动化验证与 Android 真机复核；discover 文档直达、docs 列表详情返回、profile 最近文档复访与重启恢复均确认正常
- 第四批 docs 正文内链跳转与 docs 关键词搜索复访已完成代码、自动化验证与 Android 真机复核；真机复核发现长 slug 窄屏溢出与搜索详情返回退出问题后，已补代码修复与回归测试并复测通过；调试态根层返回后重新打开卡启动页的问题已收口为 Android 根层 Back 退后台；当前已通过 `flutter test`、`flutter analyze`、`git diff --check` 与定向 docs / smoke 回归
- 第七批“docs 搜索体验增强”已完成代码、自动化验证与 Android 真机复核：搜索词会 trim 归一化，搜索 / 清除 / 翻页会回到结果顶部，从搜索结果打开内联详情后返回会恢复搜索列表上下文；真机复核发现的 Android Back 退桌面问题已修复并补 `docs_page_test.dart` 与 `smoke_test.dart` 覆盖；批次记录见 [Flutter Android MVP 第七批变更回归记录](../../Docs/records/flutter-android-mvp-regression-record-2026-05-01.md)
- 第四批 discover 论坛精选直达已完成代码与定向测试补齐：发现页论坛精选帖子可直接打开原生 forum detail，并以 `discover` 来源返回发现页；discover 的“进入论坛 / 进入文档”快捷入口也已补齐 Android Back 返回 discover 的轻量来源上下文；仍不开放发帖、评论提交、点赞、投票或编辑治理
- 第十五批至第十七批刷新体验一致性已完成代码与自动化验证：`discover / forum / docs / profile` 在已有内容刷新时保留上次可用内容，刷新失败只显示局部提示，刷新成功后清理旧提示；模拟器验证清单见 [Flutter Android MVP 刷新体验开发阶段验证清单](../../Docs/records/flutter-android-mvp-refresh-experience-checklist-2026-05-02.md)
- 通知入口只验证站内最近通知读取、单条标记已读、未读 forum 通知打开前已读回流和 forum 来源回流，不代表完整通知中心、批量已读、删除或系统通知栏推送已纳入 Android MVP

暂不作为当前阻断项：

- 系统通知栏推送触发的 `notification` handoff
- 完整通知中心、聊天、商城工作台、创作器、发帖编辑器、点赞、投票、编辑或其他桌面治理能力

## Android 平台测试 JDK 约束

Flutter Dart 层测试继续在本目录执行：

```powershell
flutter test
```

Android 平台侧 JVM 单元测试不要直接使用本机默认 `java`。当前 Windows 本机默认 JDK 可能是过新的 `25.x`，Gradle / Kotlin DSL 会在解析阶段失败。执行 Android 平台测试时固定使用 Android Studio 自带 JBR：

```powershell
cd android
$env:JAVA_HOME='D:\Program Files\JetBrains\Android Studio\jbr'
.\gradlew.bat :app:testDebugUnitTest
```

如果 Android Studio 安装路径不同，先把 `JAVA_HOME` 指向对应安装目录下的 `jbr`，不要改用 Oracle / 系统默认 JDK。
