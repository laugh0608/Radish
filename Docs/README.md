# Docs 文档目录

Radish 项目的固定文档统一维护在 `Docs/` 目录。

## 入门与总览

- [文档首页](./index.md)
- [快速开始](./guide/getting-started.md)
- [Agent 协作与执行规则](./guide/agent-collaboration.md)
- [页面真实联调与浏览器 Smoke 规则](./guide/browser-smoke.md)
- [开发路线图总览](./development-plan.md)
- [项目架构与进度图](./architecture/architecture-map.html)（本地 HTML，可展开模块、查看阶段并追踪上下游）
- [能力专题地图](./planning/topics.md)：七条能力主线、现有子专题与任务 / 验收来源。
- [第三开发阶段：真实使用增长与长期契约治理](./planning/phase-three-real-usage-contract-governance.md)
- [P3-11 发布候选整备与轻量复访补齐](./planning/p3-11-release-candidate-light-revisit.md)
- [P3-12 Web 完全化与 WebOS 收束](./planning/p3-12-web-completion-webos-retirement.md)
- [P3-12-E 正式产品成熟度与质量硬化](./planning/p3-12-product-maturity-quality-hardening.md)
- [P3-12-E8 发布工程成熟度与安全收口](./planning/p3-12-e8-release-engineering-maturity-security-closure.md)
- [首版 dev 边界](./planning/dev-first-scope.md)
- [首版 dev 功能矩阵状态表](./planning/dev-first-status-matrix.md)
- [当前进行中](./planning/current.md)
- [2026-11-04 日终代码与文档回顾](./records/day-end-doc-review-2026-11-04.md)：今日八个提交、SQLite 本次平台验收、Hangfire 日志输出修正及功能优先顺位。
- [2026-10-31 日终代码与文档回顾](./records/day-end-doc-review-2026-10-31.md)：当日 SQLite 与 Hangfire 结果及未关闭项，后续进展见最新日终记录。
- [工程改进候选清单](./planning/engineering-improvement-candidates.md)
- [Console 权限治理 V1](./guide/console-permission-governance.md)
- [Console 权限覆盖矩阵](./guide/console-permission-coverage-matrix.md)
- [Console 权限 / 菜单 / 按钮管理一期设计方案](./guide/console-authorization-phase1.md)
- [未来规划](./planning/backlog.md)
- [已完成摘要](./planning/archive.md)

## 架构与规范

- [Guide 手册索引](./guide/index.md)
- [架构总览](./architecture/overview.md)
- [开发规范](./architecture/specifications.md)
- [架构设计](./architecture/framework.md)
- [用户身份语义与公开索引](./architecture/user-identity-semantics.md)
- [API 说明索引](./guide/api-index.md)
- [数据库总览](./guide/database-overview.md)
- [认证与权限](./guide/authentication.md)
- [Token 不活跃过期治理](./guide/auth-idle-session.md)
- [运行时配置边界与系统设置](./guide/runtime-configuration-boundaries.md)
- [系统设置治理专题](./guide/system-settings-governance.md)
- [论坛内容发布可靠性与编辑历史治理](./guide/forum-content-write-reliability-governance.md)
- [镜像漏洞门禁分层](./guide/image-vulnerability-gate.md)
- [服务网关](./guide/gateway.md)
- [部署指南](./deployment/guide.md)
- [本地运行与排障手册](./guide/operations-runbook.md)
- [全项目统一日志与跨容器汇聚专题](./features/unified-logging-governance-design.md) · [Hangfire 最终输出修正](./records/unified-logging-l2-hangfire-output-2026-11-04.md)
- [第三方依赖许可治理与替代方案](./features/dependency-license-governance.md)
- [SQLite 原生依赖统一方案](./features/sqlite-native-unification-plan.md) · [实施与本机验证](./records/sqlite-native-unification-2026-10-31.md)：单一 native 来源、限定门禁、分发材料与其他平台边界。
- [SQLite Linux 双架构方案](./features/sqlite-linux-platform-validation-plan.md) · [执行与清理结果](./records/sqlite-linux-platform-validation-2026-10-31.md)：ARM64 原生 / AMD64 仿真及八 final 镜像通过；原生 x64 托管结果单独见下条。
- [PostgreSQL 接库回归方案](./features/postgres-regression-execution-plan.md) · [PG 结果](./records/postgres-regression-2026-10-31.md) · [SQLite 托管方案](./features/sqlite-hosted-native-validation-plan.md) · [最新七 job 结果](./records/sqlite-hosted-native-module-run-2026-11-04.md)：PG17 / PG16 与原包 worker 已通过；SQLite 夹具及模块识别修正后本次七 job 全部通过，旧失败保持原记录。
- [Hangfire 重建与本地交付材料方案](./features/hangfire-rebuild-delivery-plan.md)：[本机重建](./records/hangfire-rebuild-2026-10-31.md)与[来源 / 交付准备复核](./records/hangfire-source-delivery-review-2026-11-04.md)已留存；原包精确来源与正式入口余项转入后续维护 / 发行队列。
- [Hangfire Windows Razor 托管验证方案](./features/hangfire-windows-razor-validation-plan.md)：本地工具及三次 inventory 已留存，身份冲突未关闭；当前后置，不主动轮询、重试或执行 verify。
- [图片替代后的依赖评估与映射迁移方案](./features/post-image-dependency-assessment.md)
- [ORM 与 Redis 依赖评估](./features/orm-redis-dependency-assessment.md)：精确包、分发边界、缓存数据分类与候选实验停止线。
- [NoDrive 与 Valkey 隔离验证方案](./features/nodrive-valkey-isolation-validation-plan.md)：本次隔离实验的固定输入、对照矩阵、启动与清理边界。
- [NoDrive 与 Valkey 隔离验证记录](./records/nodrive-valkey-validation-2026-10-21.md)：双数据库与产物结果、缓存业务边界失败、恢复验证和清理证据。
- [上传配额边界修复方案](./features/upload-quota-boundary-fix-plan.md)：过期结算、Int64 精确容量与内存 / Redis / Valkey 回归范围，已实施验证。
- [上传配额边界修复记录](./records/upload-quota-boundary-fix-2026-10-21.md)：原失败项转绿、两种构建各 262 项回归与隔离资源清理。
- [Mapperly 映射迁移记录](./records/mapperly-migration-2026-10-21.md)：映射对照、依赖清理和本地验证边界。
- [Rust 图片处理替代评估](./features/rust-image-processing-replacement-assessment.md)
- [Rust 图片处理完整替代实施方案](./features/rust-image-processing-implementation-plan.md)
- [文档篇幅治理](./guide/document-governance.md)

## 前端与交互

- [前端设计](./frontend/design.md)
- [Radish UI 差异附录](./frontend/ui-addendum.md)
- [F4-R 家族 UI 统一接入与产品视觉重构](./features/family-ui-convergence-design.md)
- [Flutter Native 产品化与 UI 重构](./features/flutter-native-product-ui-design.md)
- [前端多壳层策略](./frontend/shell-strategy.md)
- [官方客户端、官方端点与自部署实例连接规划](./frontend/client-server-connection-plan.md)
- [Client 与 Console 跨应用导航契约](./frontend/client-console-navigation-contract.md)
- [Web UI 共享基座设计说明](./frontend/web-ui-foundation-design.md)
- [公开 Web 统一体验设计说明](./frontend/public-web-unified-experience-design.md)
- [私域与作者态 Web 工作流设计说明](./frontend/private-web-workflows-design.md)
- [可恢复错误与诊断复制](./frontend/recoverable-error-diagnostics.md)
- [代表页设计协作流程](./frontend/pencil-representative-page-workflow.md)
- [F4-R C-1 代表页代码事实审计](./frontend/f4-r-representative-page-audit.md)
- [历史设计源目录](./frontend/design-sources/README.md)
- [纯 Web 私域复访入口](./frontend/private-web-revisit.md)
- [Flutter 移动端 handoff 与回流说明](./guide/flutter-mobile-handoff.md)
- [公开内容 SEO 与分享基线](./frontend/public-seo-sharing.md)
- [Radish 电子宠物系统说明](./guide/radish-pet-system.md)
- [农场首个经营循环](./features/farm-first-loop.md)
- [Console 样式与 Token 使用说明](./frontend/console-style-guide.md)
- [视觉主题规范](./frontend/visual-theme-spec.md)
- [视觉颜色参考](./frontend/visual-color-reference.md)
- [UI 设计灵感参考](./frontend/ui-design-inspiration.md)
- [文档系统方案](./guide/document-system.md)
- [文档作者协作与审核使用说明](./guide/docs-author-collaboration.md)
- [Docs / Wiki 普通作者贡献与协作设计](./features/wiki-author-contribution-collaboration-design.md)
- [Wiki 附件隐私与生命周期权威闭环](./features/wiki-attachment-privacy-lifecycle-design.md)
- [内容治理案件、证据与动作一致性](./features/content-moderation-case-evidence-action-design.md)
- [内容治理申诉与处置纠正](./features/content-moderation-appeal-relief-design.md)
- [用户屏蔽与关系交互隔离](./features/user-block-relationship-isolation-design.md)
- [内容治理系统说明](./guide/content-moderation.md)
- [个人圈子](./features/circle.md)
- [论坛内容版本完整性与作者恢复](./features/forum-content-version-recovery-design.md)
- [论坛投票 MVP 设计方案](./features/forum-poll-mvp.md)
- [论坛问答 MVP 设计方案](./features/forum-qa-mvp.md)
- [论坛内容赞赏（胡萝卜 +1）设计方案](./features/forum-content-reward.md)
- [社区贡献徽章](./features/community-badges.md)

## 记录与验收

- [记录与验收索引](./records/index.md)
- [2026-09-06 项目全面审阅](./records/project-review-2026-09-06.md)
- [首版 dev 总回归与发布前检查单](./records/dev-first-regression-checklist.md)
- [变更回归记录模板](./records/change-regression-record-template.md)
- [人工验收模板](./records/manual-acceptance-template.md)

## 日志与回顾

- [开发日志总索引](./changelog/)
- [2026 年开发日志](./changelog/2026.md)
- [2025 年开发日志](./changelog/2025.md)

## 说明

- `Docs/` 是项目固定文档的唯一真相源
- 固定文档会在 API 启动时自动同步到前端“文档”应用
- 在线文档由用户或管理员在应用内新建，内容存储在数据库
- 规划类文档按“总览 / 当前 / 改进候选 / Backlog / 已完成摘要”分工：当前页保存即时状态，候选只记录待确认范围，历史审阅与验证事实进入 records
- `Docs/index.md`、`Docs/README.md`、`Docs/development-plan.md`、`Docs/planning/current.md` 等关键入口必须尽可能简约，只描述最近阶段、当前进度、执行入口和必要约束
- 文档篇幅按类型治理：入口 / 索引建议不超过 `300` 行、硬上限 `500` 行；架构 / 规范 / 设计建议不超过 `600` 行、硬上限 `900` 行；专题深度文档建议不超过 `800` 行、硬上限 `1200` 行
- `Docs/changelog/`、`Docs/records/` 和归档资料可放宽篇幅限制，但必须按日期、阶段或批次拆分并提供索引；超过 `1200` 行时应优先拆分或归档
- 历史批次、命令级验证流水、实现细节和长背景应写入 `Docs/changelog/`、`Docs/planning/archive.md` 或对应专题文档，避免 AI / Agent 在新会话中读取无关背景浪费上下文
