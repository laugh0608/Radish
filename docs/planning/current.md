---
maintenance: living
status: open
---

# 当前进行中

**MAINTENANCE · 长期维护与观察**。2027-01-01 经项目所有者确认，Phase 4 结束 F4 主动功能开发。长期实例待部署，官方服务尚未开放，各平台原有验收条件继续保留。

## 接下来的事项

**没有默认开发任务。** 按根入口默认只读。收到故障、安全报告或可复现反馈，先判断影响与优先级。项目所有者明确任务后仅处理对应范围，结束后回到观察。持续开发需单独确认目标、验收和停止线。见[反馈与重开流程](post-release-maintenance-feature-completion.md)。

2027-01-01 已将原仓转移至 [RadishIntelligence/Radish](https://github.com/RadishIntelligence/Radish)，迁移时核对两分支与 17 个标签。[组织迁移与交付清单](organization-transfer.md)记录权限变化。[PR #80](https://github.com/RadishIntelligence/Radish/pull/80) 已合并回灌。首次试发被前端镜像扫描拦截，修复后用新测试标签复验，通过后从同一提交发正式版。长期实例待服务器就绪后独立验收。

## 条件满足后再启动

- **Android 默认入口受阻。** 有两套 Flutter 与 Chrome 共同受信的 HTTPS 站点后，单独确认[复验](../frontend/client-server-connection-plan.md#android-seventh)范围。按 APK 摘要区分第五批原包的发现、登录与切站，以及新版默认入口的通知回流、已读隔离、来源返回和故障恢复。保留严格校验，专用包结论限于该包。
- **内容发现按[已有候选](backlog.md#discovery-review)复评。** 保留“待解决优先”，只有读者需要完全排除已解决问题时才评估独立筛选，暂不扩大推荐入口或调整计分。
- **官方服务开放后按[客户端连接标准](../frontend/client-server-connection-plan.md#验收标准)单独验收。** Gateway 标准 OIDC 发现和 JWKS 已通过[本机 HTTPS 双实例验收](../records/gateway-oidc-https-2026-12-17.md)，签发方、协议地址、签名公钥与单站故障隔离均符合预期。原生实例发现和固定登录路径保持不变。
- **桌面平台后置。** 准备正式发行且确认相应平台范围后，再按届时机器启动 P8-C Windows、P8-D Linux 与 P8-E 成组验收。核对工具链、安全存储、窗口输入、重启和分发条件。
- [牧场](./community-platform-next-proposals.md#farm)暂缓，待社区复访场景和产物用途明确后再评审。[受信插件](./community-platform-next-proposals.md#plugins)等待具体扩展需求。两者均不阻塞客户端或 F4 收口。
- 通知摘要已完成双库验收。分页总数查询保留为独立性能候选，有收件箱分页端到端性能依据时再评审。[摘要复验与分页评估](../records/notification-inbox-summary-review-2026-12-01.md#summary-sql-reuse-validation)
- 日志生产候选开关维持关闭。实际部署另核目标架构、七类来源、镜像、daemon 路径、容量及停写备份顺序。慢 SQL 同语句聚合等待安全指纹。[部署预检](../features/unified-logging-l3-ingest-plan.md#l1-l3-compose-preflight) · [告警契约](../features/unified-logging-governance-design.md#首轮查询和告警入口)

数据库、浏览器和移动端按功能需要验证。保留已有模拟器和用户数据。使用容器或模拟器前核对可用空间，结束或中止仅清理本轮测试数据、临时卷和实例，保留共享资源与宿主原件。

以上条件不自动授权实施。仅绑定本机 `127.0.0.1` 的隔离联调服务按根入口 `AGENTS.md` 事前说明命令、端口与影响，结束后清理。依赖安装、长驻服务、容器、外部通信、平台操作和发布部署按当次任务确认范围。

## 客户端交付目标

按 2026-10-12 确认的[连接规划](../frontend/client-server-connection-plan.md)，同一安装包应支持运行时选择官方或自部署服务。官方服务尚未开放。macOS 已通过[本机双站联验](../records/f4-flutter-native-macos-dual-instance-runtime-2026-12-12.md)。Android 手机和平板专用包分批验证了[切站](../frontend/client-server-connection-plan.md#android-dual-instance)、[评论回流](../frontend/client-server-connection-plan.md#android-notification-return)和[断站恢复](../frontend/client-server-connection-plan.md#android-seventh)。

## 产品线成熟度

下表区分已发布产品的维护状态、原生平台建设与分发状态；一个平台的 `Go` 不替代其他平台或分发门禁。

| 产品 / 平台 | 已成立的结论 | 仍未关闭的边界 |
| --- | --- | --- |
| Web（PC / mobile） | 正式 Web 已发布。F4-B 至 F4-Q、F4-S 与 F4-R Web 页面族和主题门禁已关闭 | 按反馈维护。后续改动逐批回归、发布与部署复核 |
| Web 与 Console 登录 | [本机换码超时联验](../records/web-console-oidc-timeout-2027-01-01.md)通过，六组桌面和移动视口故障恢复均可回到原页面 | 修复仍在开发分支，长期实例与生产环境未验 |
| Flutter 共享层 | P1–P5 首轮主题、页面族与成组静态门禁已关闭，论坛返回保护、回答回执、评论通知回流、窄屏布局与断站提示已通过自动回归 | 新改动仍按影响面复核；共享测试不替代平台验收 |
| Android | P6 的 `Android UI AVD RC Go` 保留。专用包双 AVD 分批验证登录、切站、进程重建、故障恢复、窄屏提示及真实评论和点赞通知回流 | 原包与新版默认入口受信 HTTPS 复验、P6-C 真机、正式签名与外部分发 |
| iOS | P7-C `Simulator Go`、P7-D1 minimal readiness 已关闭 | 无付费会员与测试真机，P7-D2 / D3 暂缓；External TestFlight / App Store 后置 |
| macOS | P8-B1 工程与 P8-B2 单实例本地运行态 `Go`。应用下限 13.0，双架构 Release 已在 Apple Silicon 复验本地双实例、论坛详情、会话恢复与登录回调 | 最低系统实机兼容性、正式签名与跨版本登录延续、公证、安装包与分发 |
| Windows / Linux | 共享 expanded UI 可继承；runtime 仍为显式 `unsupported` 内存 shell | Windows P8-C、Linux P8-D 平台建设及 P8-E 成组门禁 |

正式产品线只保留 Web 与 Flutter Native；Web 优先，Flutter mobile-first、desktop stage-gated。WebOS `/desktop` 仅历史兼容，Tauri 正式弃用。

## 当前平台边界

- macOS 已使用真实安全存储与 native auth owner。无付费会员的 ad-hoc 候选使用加密本机登录 Keychain，固定 `first_unlock_this_device`、`synchronizable: false` 与 `usesDataProtectionKeychain: false`；未来正式签名时重新评估。
- 本机 Xcode 27.2 的构建兼容性已复核。应用最低版本为 macOS 13.0，RunnerTests 为 14.0。arm64 Debug 和 arm64 / x86_64 Release 均通过本机构建及 ad-hoc 签名检查。[编译边界](../features/flutter-native-product-ui-design.md#macos-build-compatibility)
- macOS 单实例证据来自独立 Debug 应用，双实例证据来自已核对内容摘要的独立 Release。两者均通过深度签名校验。不要用会改写 framework 的 `flutter run / attach` 代替独立候选验收。
- iOS 近期 Internal TestFlight 临时复用生产 Gateway 的裁决继续有效，但 D2 / D3 尚未执行；该裁决不授权访问生产数据或执行 Apple 外部操作。
- 以上具体契约以[Flutter Native 专题](/features/flutter-native-product-ui-design)和对应记录为准。

<a id="客户端暂停点p8-c-windows-readiness"></a>

## 发布准备期的 P8-C Windows readiness

2026-11-21 的 [Windows 11 ARM64 盘点](../records/f4-flutter-native-p8c-windows-readiness-2026-11-21.md)仅记录原 UTM 环境。发布准备期在届时的 Windows 机器重新核对架构、可用空间、Flutter / Dart、MSVC 与 SDK。

候选按原生 ARM64 Flutter、Win32 runner、系统浏览器 OIDC、用户级 DPAPI、非敏感 preferences、窗口输入与关闭重启验收。工具安装、runner 生成、隔离服务启动和候选验收按说明范围分别确认。[命令、影响、证据与清理](../features/flutter-native-p8c-windows-plan.md)

## 功能优先与依赖维护边界

2026-11-04 确认的功能优先阶段已结束。按实际风险、变更和发行计划复核来源、构建复现及分发材料，不自动展开后置清单。

依赖治理已完成的图片 / 映射替代、NoDrive 采用、重点 notices、SQLite 统一及本次平台验收保持原结论，详见[依赖切片](../features/dependency-license-governance.md#delivery-slices)。Hangfire 原包 PDB / 来源补证、Windows Razor 重现、源码材料生成及正式入口、NoDrive / SystemCommon 询证、SNI 发行核对和 Valkey 是否迁移，均保留到所属专题的后续维护 / 发行队列；不继续主动询证、轮询上游或推进专用验证，不自动恢复。

实际可达的安全问题、运行故障、数据一致性问题及 `P0/P1` 仍按风险及时处理。正式发行前核对与该产物实际分发相关的条件；后置补证不构成发行放行，也不降低现有运行、测试和安全门禁。

## 审阅改进候选

[工程改进候选](engineering-improvement-candidates.md)保留六项的范围和验收条件，选定批次后再复核，不自动进入功能队列。[验证基线](../guide/validation-baseline.md)列出类型检查覆盖限制与补充命令。

## 并行维护线

- 日志已登记来源见[事件契约](../features/unified-logging-contract.md)，诊断和后续项见[出口评审](../records/unified-logging-exit-review-2026-11-21.md)。既有事务、响应、缓存与表情存储问题按各自专题处理。[未关闭边界](../records/day-end-doc-review-2026-10-02.md#独立问题与未关闭边界) · [表情管理记录](../records/unified-logging-l2-sticker-controller-2026-10-07.md)
- 接收明确的 `P0/P1` 生产故障、用户反馈、安全、依赖、迁移和部署问题；P2/P3 按同类问题成组处理。
- 公开 head、动态 sitemap、生产域名、镜像漏洞门禁和多实例附件基础设施按真实触达范围维护。
- WebOS 只处理阻断级兼容；Flutter 承接高价值原生路径，不机械追平 Web。
- 时间语义继续由 baseline 约束；`SystemConfigStorageCoordinator.cs` 的既有 `DateTime.Now` 已清零，不再列为待修复项。
- 主动生产使用数据采集按[原条件](post-release-maintenance-feature-completion.md#usage-evidence-freeze)继续冻结。进入维护、获得服务器或部署实例均不自动重启。

## 当前不做

- 不继续把依赖原包 PDB、上游构建完全复现、公开询证或源码材料生成列作功能开发前置；不自动复核或重试后置的 Hangfire 专项。来源 / 发行未关闭项仍保留，正式发行按实际范围单独核对。
- 不因 F4-N 关闭而扩入 `PostAnswer`、自定义理由、自定义金额、重复赞赏或独立赞赏中心。
- 不把 F4-O 扩成回答投票、复杂排序、悬赏、萝卜币、独立问答 App 或全量 PublicId 迁移。
- F4-Q 已关闭，不回拉标签关注、个性化推荐、标签首页、SSR / SSG 或公开个人页 sitemap；商品评价不扩入媒体、回复、评价有用或独立评价中心，公开等级不扩为公开经验详情。
- R3-F02 已关闭，不借主题收口新增认证、自服务或权限能力。
- 不恢复 Tauri、不扩展 WebOS、不引入 Flutter Web，不重启主动生产证据采集。
- 停用 Pencil，既有 `.pen`、预览和评审记录归档。后续按[代表页设计流程](/frontend/pencil-representative-page-workflow)更新受影响的结构和状态。
- 不为日常单个文档或小提交频繁创建 `dev -> master` PR；完整功能批次形成后统一集成。

## 最近结论

- 2027-01-01 [Web 与 Console 换码超时恢复](../records/web-console-oidc-timeout-2027-01-01.md)已通过 Chromium 桌面与移动视口联验。Web 同源会话 F4-B 仍默认关闭。
- 2027-01-01 [Flutter 换码](../frontend/client-server-connection-plan.md#authorization-code-timeout)限时 15 秒，超时关闭连接，不重发授权码。已验证原站重登、切站登录及迟到响应隔离。静态分析和 633 项测试通过，未新增设备验收。
- 2027-01-01 [Android 双站复验](../records/f4-flutter-android-recovery-2027-01-01.md)完成。新版默认包连接不受信的站点时，发现页可提示失败并重试。专用包 A → B → A 已读隔离通过，B 停服重启应用后重试恢复会话，未再次换码。
- 2027-01-01 [Auth 开发证书](../guide/authentication.md#local-auth-certificate)已轮换。桌面和移动 Web 使用默认 Auth 证书配置与本地 Authority，经隔离 Gateway 登录并刷新成功。
- 2027-01-01 [Web 公开主页双账号实测](../features/user-block-relationship-isolation-design.md#profile-denial-live)在 `962a29dc` 使用临时证书通过。通知前拒绝即停用互动并重读一次，迟到响应未覆盖计数或触发跳转。
- 2026-12-23 [Web 公开主页](../features/user-block-relationship-isolation-design.md#profile-interaction-denied)收到互动拒绝后立即停用旧操作并重读权限。重读失败只重试读取，普通网络失败可重试原操作。桌面和移动 Web 各通过 16 个模拟场景。
- 2026-12-23 [Web 社区关系链](../features/circle.md#circle-live-relationships)在 `00d453e6` 上经本机 Gateway、OIDC 和隔离 SQLite 联验。桌面与移动 Web 的互关、取消、屏蔽、解除、分发过滤和圈子返回通过。两端各通过 13 个公开主页模拟场景，另用真实写入确认迟到的关注响应不能覆盖屏蔽结果。
- 2026-12-23 [Flutter 实例发现](../frontend/client-server-connection-plan.md#discovery-failures)仅在明确的证书异常时提示证书问题，其他 TLS 异常提示安全连接失败。静态分析和 626 项测试通过。本机对照中，握手中断和不受信的自签证书均触发握手异常，自签证书仍被拒绝。
- 2026-12-23 [发现页](../features/discover-public-app.md#discover-feed-pagination)、[圈子](../features/circle.md#circle-page-recovery)已验分页和迟到响应隔离。[登录态分发](../features/forum-features.md#feed-visibility)在 SQLite 与 PostgreSQL 验证了禁用、恢复和双向屏蔽。
- 12 月的[双站与 Gateway 验收](../records/day-end-doc-review-2026-12-17.md)、[macOS 会话与回调](../records/f4-flutter-native-macos-session-recovery-2026-12-12.md)、[六项提案的分项证据](community-platform-next-proposals.md)按原候选读取。[原生实例发现](../frontend/client-server-connection-plan.md#discovery)和[普通 Web 同源会话](../features/auth-session-overnight-recovery-plan.md#web-session-repair)默认关闭。Web 访客可直接浏览 `/discover`。
- [日志出口](../records/unified-logging-exit-review-2026-11-21.md)仅覆盖 OrbStack 隔离候选登记来源。保留首次同步前崩溃窗口，满卷未观测尾段数量未知。
- **源码版本**为 `27.1.1`。[组织首版发布记录](../records/m15-release-record-v27.1.1-2027-01-01.md)包含五镜像、升级与回滚说明。实际发行状态以 [GitHub Releases](https://github.com/RadishIntelligence/Radish/releases) 和镜像摘要为准。此次不部署生产实例，不分发原生客户端。
- **迁移前正式版**为 `v26.8.1-release`（2026-08-15，正式 tag 与五镜像已发布）。旧预发布 `v26.8.2-test` 指向 `3d87eb37`，保留原标签。

## 规划阅读链

[整体路线图](../development-plan.md) → [能力专题地图](topics.md) → 相关子专题 → [验收记录](../records/index.md)。历史阶段见[已完成规划](archive.md)。

## 验证与执行入口

- 开发中按风险执行定向测试、type-check、build、changed-only lint、repo hygiene 与 `git diff --check`。合并前执行批次级 baseline、范围复核及命中影响面的后端和身份验证。
- 真实 Smoke 只在专题或成组功能验收时执行；仅绑定本机 `127.0.0.1` 的隔离联调服务事前说明命令、端口与影响后可启动且结束必须清理，面向外部网络、真实账号或持久数据的服务仍须取得当次授权。历史测试数量不替代当前候选验证。
- [Flutter Native 产品化与 UI 重构](/features/flutter-native-product-ui-design)
- [P8-A desktop readiness](/records/f4-flutter-native-p8a-desktop-platform-readiness-2026-09-05) · [P8-B readiness](/records/f4-flutter-native-p8b-macos-platform-foundation-readiness-2026-09-05) · [P8-B1 实施](/records/f4-flutter-native-p8b1-macos-platform-foundation-implementation-2026-09-05) · [P8-B2 运行验收](/records/f4-flutter-native-p8b2-macos-local-runtime-acceptance-closure-2026-09-05)
- [工程改进候选清单](/planning/engineering-improvement-candidates) · [验证基线说明](/guide/validation-baseline)
- [开发路线图](/development-plan) · [记录索引](/records/) · [旧入口历史流水](/records/f4-planning-entry-history-2026-09-06)
