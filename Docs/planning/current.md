# 当前进行中

> 本页维护即时状态、执行顺位与必要停止线。产品方向见[开发路线图](/development-plan)，批次事实见[记录索引](/records/)；旧入口流水已迁入[历史记录](/records/f4-planning-entry-history-2026-09-06)。

## 规划阅读链

[整体路线图](../development-plan.md) → [能力专题地图](topics.md) → [统一日志](../features/unified-logging-governance-design.md)、[Flutter Native](../features/flutter-native-product-ui-design.md)与[客户端连接](../frontend/client-server-connection-plan.md)。依赖来源与发行材料由[原专题切片](../features/dependency-license-governance.md#delivery-slices)保留，按维护 / 发行节点复核。

## 当前状态

- **阶段**：`Phase 4：长期维护与功能完成`
- **当前子阶段**：`F4 既有功能持续完成`
- **工程第一顺位**：`已规划功能完成主线`；2026-11-04 项目所有者明确要求优先补齐功能缺口，再转入以长期运营 / 维护为主的节奏，依赖来源补证等后置。
- **当前主线为 Android 双实例验收与论坛通知回流（2026-12-17）**。macOS 已完成本机双实例主流程。牧场首批评审决定暂缓。Windows / Linux 平台建设留到发布准备期。普通 Web 会话已完成隔离候选验收，正式开关保持关闭。[社区功能与平台治理六项提案](./community-platform-next-proposals.md)
- **2026-12-08 规划复核**将 Windows / Linux 移至发布准备期。2026-11-10 曾按日志、Native、客户端连接排序。11 月规划以 `8d6cc63a` 集成的成果为基线。[规划复核记录](../records/planning-closeout-2026-11-10.md)
- **日志出口评审（2026-11-21）**。OrbStack 隔离候选通过登记来源、诊断及数据保全评审。继续接受普通运行日志首次同步前的崩溃窗口，满卷未观测尾段数量保持未知。实际部署预检与慢 SQL 安全指纹单列。[出口评审](../records/unified-logging-exit-review-2026-11-21.md) · [最终联验](../records/unified-logging-exit-console-2026-11-21.md)
- **源码候选版本**为 `26.8.2`。2026-12-17 核对 `dev@f195d9f8` 时，本地已有 `v26.8.2-test`，指向 8 月 23 日的 `3d87eb37`。该标签只对应当时的代码。下次测试发布先核对拟发布提交和已有标签，保留旧标签，按[版本规则](../guide/version-governance.md#tag-规则)选未占用的标识。当前候选的测试发布、镜像和部署均需另验。
- **最近正式发布**：`v26.8.1-release`（2026-08-15，正式 tag 与五镜像已发布）。生产部署与长期运维由项目所有者独立负责，不作为当前开发顺位或功能验收前置。

## 客户端交付目标

2026-10-12 已确认[客户端连接规划](../frontend/client-server-connection-plan.md)。同一个官方安装包应支持运行时选择官方端点或用户自部署后端，无需重新编译。macOS 的游客选择、认证隔离、本地私域隔离和[运行时切换](../frontend/client-server-connection-plan.md#runtime-switch)已通过[本地双实例主流程联验](../records/f4-flutter-native-macos-dual-instance-runtime-2026-12-12.md)。[Android 第五批](../frontend/client-server-connection-plan.md#android-dual-instance)在手机和平板 AVD 上用同一专用包完成 A → B → A。原包未通过本机证书校验，帖子评论通知无法跳转。[验收记录](../records/f4-flutter-native-android-dual-instance-2026-12-17.md)。官方服务暂未开放。

## 功能优先与依赖维护边界

2026-11-04 项目所有者调整此前依赖专题优先的顺位：先完成已经确认的产品 / 平台功能，再以长期运营和维护为主逐项完善来源、构建复现及发行材料。当前仍属于功能完成阶段，不提前宣称进入稳定运营，也不因该调整重启主动生产使用数据采集。

依赖治理已完成的图片 / 映射替代、NoDrive 采用、重点 notices、SQLite 统一及本次平台验收保持原结论，详见[依赖切片](../features/dependency-license-governance.md#delivery-slices)。Hangfire 原包 PDB / 来源补证、Windows Razor 重现、源码材料生成及正式入口、NoDrive / SystemCommon 询证、SNI 发行核对和 Valkey 是否迁移，均保留到所属专题的后续维护 / 发行队列；不继续主动询证、轮询上游或推进专用验证，不自动恢复。

实际可达的安全问题、运行故障、数据一致性问题及 `P0/P1` 仍按风险及时处理。正式发行前核对与该产物实际分发相关的条件；后置补证不构成发行放行，也不降低现有运行、测试和安全门禁。

## 接下来的事项

1. **先评估 [Flutter 帖子评论通知回流](../features/notification-center-deepening.md#flutter-forum-target)。** 真实评论通知在旧列表中缺少导航字段。优先评估共享通知仓库读取 `GetInbox` 的 `voTarget`，按 `voGroupId` 标记单组已读。先确认旧站点支持范围、其他平台影响与失败处理，再动代码。保留不可用目标只读、退出后丢弃迟到响应及无实例归属的外部跳转停用规则。
2. **复验 [Android 原包的双实例连接](../frontend/client-server-connection-plan.md#android-dual-instance)。** 准备 Flutter 与系统浏览器共同信任的两套 HTTPS 入口。按摘要区分现有原包、临时 CA 专用包和后续修复包。先用原包复验实例发现与切站。修复回流后，再用新候选从真实通知进入两站同编号的帖子，核对评论定位、已读隔离和返回。另核对单站断开时的证书错误提示。启动与清理范围单独确认。
3. **官方服务开放后按[客户端连接标准](../frontend/client-server-connection-plan.md#验收标准)单独验收。** Gateway 标准 OIDC 发现和 JWKS 已通过[本机 HTTPS 双实例验收](../records/gateway-oidc-https-2026-12-17.md)，签发方、协议地址、签名公钥与单站故障隔离均符合预期。原生实例发现和固定登录路径保持不变。
4. **功能收口后集中验收桌面平台。** 日志候选与计划内产品功能完成、准备正式发布并转入长期维护时，再启动 P8-C Windows、P8-D Linux 和 P8-E 成组验收。届时按平台核对工具链、安全存储、窗口输入、重启和分发条件。日常功能迭代在本机 macOS 验证，产品需要的数据库和浏览器按功能使用。

数据库、浏览器和移动端按功能需要验证。保留已有模拟器和用户数据。使用容器或模拟器前核对可用空间，结束或中止仅清理本轮测试数据、临时卷和实例，保留共享资源与宿主原件。

[牧场](./community-platform-next-proposals.md#farm)暂缓，待社区复访场景和产物用途明确后再评审。[受信插件](./community-platform-next-proposals.md#plugins)等待具体扩展需求。两者均不阻塞客户端或 F4 收口。

通知摘要已完成双库验收。分页总数查询保留为独立性能候选，有收件箱分页端到端性能依据时再评审。[摘要复验与分页评估](../records/notification-inbox-summary-review-2026-12-01.md#summary-sql-reuse-validation)

日志生产候选开关维持关闭。实际部署另核目标架构、七类来源、镜像、daemon 路径、容量及停写备份顺序。慢 SQL 同语句聚合等待安全指纹。[部署预检](../features/unified-logging-l3-ingest-plan.md#l1-l3-compose-preflight) · [告警契约](../features/unified-logging-governance-design.md#首轮查询和告警入口)

个人开发继续只保持一个主要功能专题；上述是已有缺口与推进队列，不授权同时实施多个专题。仅绑定本机 `127.0.0.1` 的隔离联调服务按根入口 `AGENTS.md` 事前说明命令、端口与影响后启动并在任务结束清理；依赖安装、面向外部网络/真实账号/持久数据的长驻服务与容器、外部通信、平台操作和发布部署仍按当前任务具体范围取得当次授权。

## 产品线成熟度

下表区分已发布产品的维护状态、原生平台建设与分发状态；一个平台的 `Go` 不替代其他平台或分发门禁。

| 产品 / 平台 | 已成立的结论 | 仍未关闭的边界 |
| --- | --- | --- |
| Web（PC / mobile） | 正式 Web 已发布；F4-B 至 F4-Q、F4-S 与 F4-R Web 页面族 / 主题门禁已关闭 | 后续维护、每批候选回归和独立发布 / 部署复核 |
| Flutter 共享层 | P1–P5 首轮主题、页面族与成组静态门禁已关闭，论坛详情页返回保护与回答回执已通过定向测试 | 新改动仍按影响面复核；共享测试不替代平台验收 |
| Android | P6 的 `Android UI AVD RC Go` 保留。专用包双 AVD 验证登录、评论、退出切站、进程重建及单站恢复 | 原包受信任 HTTPS 复验、帖子评论通知回流、P6-C 真机、正式签名与外部分发 |
| iOS | P7-C `Simulator Go`、P7-D1 minimal readiness 已关闭 | 无付费会员与测试真机，P7-D2 / D3 暂缓；External TestFlight / App Store 后置 |
| macOS | P8-B1 工程与 P8-B2 单实例本地运行态 `Go`。应用下限 13.0，双架构 Release 已在 Apple Silicon 复验本地双实例、论坛详情、会话恢复与登录回调 | 最低系统实机兼容性、正式签名与跨版本登录延续、公证、安装包与分发 |
| Windows / Linux | 共享 expanded UI 可继承；runtime 仍为显式 `unsupported` 内存 shell | Windows P8-C、Linux P8-D 平台建设及 P8-E 成组门禁 |

正式产品线只保留 Web 与 Flutter Native；Web 优先，Flutter mobile-first、desktop stage-gated。WebOS `/desktop` 仅历史兼容，Tauri 正式弃用。

## 最近结论

12 月 16–17 日，PR #79 已合入 `master` 并回灌 `dev`。随后 Gateway 标准发现与 JWKS 通过本机双站验收。Android 第五批分别记录原包受阻与专用包实测结果。[两日提交与文档复核](../records/day-end-doc-review-2026-12-17.md)

12 月 12 日，双实例主流程、评论编辑、论坛详情和会话恢复均已提交至 `dev`，代码基线为 `032c6bf0`。各次复验的候选与提交对应关系见[日终回顾](../records/day-end-doc-review-2026-12-12.md)。

12 月 12 日，[macOS 会话与回调复验](../records/f4-flutter-native-macos-session-recovery-2026-12-12.md)覆盖同包重启、令牌过期、刷新超时、并发 401 和刷新中退出。刷新未完成时不能切站，旧站迟到结果不会恢复身份。应用已在前台也会主动取回调。更换临时签名时可[等待钥匙串或以游客进入](../features/flutter-native-product-ui-design.md#macos-session-recovery)，跨签名自动沿用登录没有保证。

12 月 12 日，[匿名发现](../frontend/client-server-connection-plan.md#discovery)默认关闭。macOS 的[第五批双实例联验](../frontend/client-server-connection-plan.md#dual-instance)已跑通 A → B → A。同一候选在两站独立登录、评论、退出和恢复。最近阅读及通知按实例隔离，单站不可用时不会静默回退。切换须先退出并明确确认，旧版会话须重登。[详情页复验](../records/f4-flutter-native-macos-detail-leave-2026-12-12.md)确认两站[六类输入](../features/flutter-native-product-ui-design.md#forum-detail-leave)的返回保护、提交与回读。评论编辑按 UTC 计算期限，回答按单条写入回执合并。

12 月 7 日，农场首批完成 SQLite、PostgreSQL 与隔离 PC / mobile 联验。从 Workbench 进入，完成领种、播种、五分钟成熟、收获入仓和再次播种。[农场契约](../features/farm-first-loop.md) · [验收记录](../records/farm-first-loop-2026-12-07.md)

12 月 7 日，第三方 API Key 完成公开 Wiki 目录隔离试点。Console 实例授权、一次性签发、限时轮换、撤销和按应用限额已验收，正式配置默认关闭。[试点契约](../features/open-platform.md#第三方-api-key-试点) · [验收记录](../records/integration-api-key-wiki-catalog-2026-12-07.md)

12 月 7 日，社区贡献徽章完成首次发布公开主题、首次公开回答获采纳和首次公开 Wiki 贡献获批。本人可选公开展示，Console 按徽章治理，来源按当前匿名可读性和授予规则复核。[公开主题验收](../records/community-badges-first-topic-2026-12-07.md) · [回答采纳验收](../records/community-badges-accepted-answer-2026-12-07.md) · [Wiki 贡献验收](../records/community-badges-wiki-contribution-2026-12-07.md)

12 月 7 日，通知摘要通过 SQLite 和隔离 PostgreSQL 的正确性与性能验收。按连接配置复用 SQL 消除了重复构造开销，5% / 80% 软删下两库大样本的 P95 在两轮复验中均下降。分页版本冲突、旧接口和同时间戳页序均通过回归。[双库验收记录](../records/notification-inbox-summary-review-2026-12-01.md#summary-sql-reuse-validation)

12 月 1 日将 PR #78 合入 `master` 并回灌 `dev`。论坛覆盖索引迁移已通过 SQLite 和隔离 PostgreSQL 验收，发布候选仍需复核备份恢复、停写窗口和重建开销。通知摘要已在 SQLite 验证分类、并发版本和旧接口。[日终提交回顾](../records/day-end-doc-review-2026-12-01.md) · [论坛迁移验收](../records/forum-count-index-probe-2026-12-01.md#迁移验证)

11 月 28 日复核了普通 Web 会话的停用撤销、凭据隔离和旧页迁移。最后一轮在 PC 和移动触屏浏览器中分别交替刷新普通 Web 与 WebOS，八次受保护读取均匹配各自账号与租户。正式开关保持关闭，原始掉线反馈的实例与入口无法追溯。[日终提交回顾](../records/day-end-doc-review-2026-11-28.md) · [验收矩阵](../features/auth-session-overnight-recovery-plan.md#修复验收)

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

## 审阅改进候选

- 候选排序、影响面与完成标准统一维护在[工程改进候选清单](/planning/engineering-improvement-candidates)。
- 上述工程改进候选仍仅完成审阅；类型检查、Outbox、管理端安全边界、Web 加载、Flutter CI 与结构治理均未因本次文档更新取得实施授权。
- 候选仍列于工程改进清单。选定批次后再确认方案与顺位。
- 类型检查的已知覆盖限制和补充命令见[验证基线说明](/guide/validation-baseline)。

## 并行维护线

- 日志已登记来源见[事件契约](../features/unified-logging-contract.md)，诊断和后续项见[出口评审](../records/unified-logging-exit-review-2026-11-21.md)。既有事务、响应、缓存与表情存储问题按各自专题处理。[未关闭边界](../records/day-end-doc-review-2026-10-02.md#独立问题与未关闭边界) · [表情管理记录](../records/unified-logging-l2-sticker-controller-2026-10-07.md)
- 接收明确的 `P0/P1` 生产故障、用户反馈、安全、依赖、迁移和部署问题；P2/P3 按同类问题成组处理。
- 公开 head、动态 sitemap、生产域名、镜像漏洞门禁和多实例附件基础设施按真实触达范围维护。
- WebOS 只处理阻断级兼容；Flutter 承接高价值原生路径，不机械追平 Web。
- 时间语义继续由 baseline 约束；`SystemConfigStorageCoordinator.cs` 的既有 `DateTime.Now` 已清零，不再列为待修复项。
- 主动生产使用数据采集继续冻结到计划内功能完成、没有明确维护任务且项目所有者确认的最终收尾阶段。

## 当前不做

- 不继续把依赖原包 PDB、上游构建完全复现、公开询证或源码材料生成列作功能开发前置；不自动复核或重试后置的 Hangfire 专项。来源 / 发行未关闭项仍保留，正式发行按实际范围单独核对。
- 不因 F4-N 关闭而扩入 `PostAnswer`、自定义理由、自定义金额、重复赞赏或独立赞赏中心。
- 不把 F4-O 扩成回答投票、复杂排序、悬赏、萝卜币、独立问答 App 或全量 PublicId 迁移。
- F4-Q 已关闭，不回拉标签关注、个性化推荐、标签首页、SSR / SSG 或公开个人页 sitemap；商品评价不扩入媒体、回复、评价有用或独立评价中心，公开等级不扩为公开经验详情。
- R3-F02 已关闭，不借主题收口新增认证、自服务或权限能力。
- 不恢复 Tauri、不扩展 WebOS、不引入 Flutter Web，不重启主动生产证据采集。
- 停用 Pencil，既有 `.pen`、预览和评审记录归档。后续按[代表页设计流程](/frontend/pencil-representative-page-workflow)更新受影响的结构和状态。
- 不为日常单个文档或小提交频繁创建 `dev -> master` PR；完整功能批次形成后统一集成。

## 验证与执行入口

- 开发中按风险执行定向测试、type-check、build、changed-only lint、repo hygiene 与 `git diff --check`。合并前执行批次级 baseline、范围复核及命中影响面的后端和身份验证。
- 真实 Smoke 只在专题或成组功能验收时执行；仅绑定本机 `127.0.0.1` 的隔离联调服务事前说明命令、端口与影响后可启动且结束必须清理，面向外部网络、真实账号或持久数据的服务仍须取得当次授权。历史测试数量不替代当前候选验证。
- [Flutter Native 产品化与 UI 重构](/features/flutter-native-product-ui-design)
- [P8-A desktop readiness](/records/f4-flutter-native-p8a-desktop-platform-readiness-2026-09-05) · [P8-B readiness](/records/f4-flutter-native-p8b-macos-platform-foundation-readiness-2026-09-05) · [P8-B1 实施](/records/f4-flutter-native-p8b1-macos-platform-foundation-implementation-2026-09-05) · [P8-B2 运行验收](/records/f4-flutter-native-p8b2-macos-local-runtime-acceptance-closure-2026-09-05)
- [工程改进候选清单](/planning/engineering-improvement-candidates) · [验证基线说明](/guide/validation-baseline)
- [开发路线图](/development-plan) · [记录索引](/records/) · [旧入口历史流水](/records/f4-planning-entry-history-2026-09-06)
