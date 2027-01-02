# Radish 协作约定

本文件与 [RadishIntelligence/.github `agent-policy/v1`](https://github.com/RadishIntelligence/.github/tree/main/agent-policy/v1) 对齐，且**单仓完全自包含**（单仓会话启动时无需跨仓读取外部文件）。本文仅保留启动即生效的长期边界与路由，不承载阶段状态、临时门禁或专题细节。

## 称呼、语言与基本原则

- 对话开场与结束总结称呼项目所有者为 `萝卜SAMA`。
- 默认使用简体中文讨论与撰写文档；代码标识符、配置键、命令、路径与协议字段保留原文。
- `docs/` 是项目文档唯一真相源，当前阶段、优先级与停止线以[当前进行中](docs/planning/current.md)为准。
- 只读任务所需最小文档链，不默认展开 `docs/changelog/`、`docs/records/`、`docs/planning/archive.md` 或历史 RC 材料。
- 严格区分已实现、已验证与规划，结论以代码与实测为据；文档与实现冲突时先判过期方并统一修正，不靠放宽检查掩盖问题。
- 项目所有者在当前任务中的明确要求优先于仓库默认流程；触及架构、规则、接口、依赖或运行时边界时，仍须先说明影响并确认范围。

## 任务文档路由

| 任务 | 优先读取 |
| --- | --- |
| 当前阶段、优先级、下一步 | [当前进行中](docs/planning/current.md)；不足时再读[开发路线图总览](docs/development-plan.md) |
| Agent 协作、开发节奏、生产证据边界 | [Agent 协作与执行规则](docs/guide/agent-collaboration.md) |
| 架构、分层、编码与接口规范 | [架构总览](docs/architecture/overview.md)、[开发规范](docs/architecture/specifications.md)、[开发框架说明](docs/architecture/framework.md) |
| 本地验证、CI 对齐、回归入口 | [验证基线说明](docs/guide/validation-baseline.md) |
| 页面联调与浏览器 Smoke | [浏览器 Smoke 规则](docs/guide/browser-smoke.md) |
| 环境、启动、端口与排障 | [快速开始](docs/guide/getting-started.md)、[运行与排障](docs/guide/operations-runbook.md) |
| 配置与数据库 | [配置管理](docs/guide/configuration.md)、[数据库总览](docs/guide/database-overview.md) |
| Web 与 Flutter 多端边界 | [前端设计](docs/frontend/design.md)、[前端多壳层策略](docs/frontend/shell-strategy.md)、相关功能专题 |
| UI、主题与代表页设计 | [UI 差异附录](docs/frontend/ui-addendum.md)、[视觉主题](docs/frontend/visual-theme-spec.md)、[颜色参考](docs/frontend/visual-color-reference.md)、[设计源与 Penpot 评审](docs/frontend/design-sources/README.md)（代表页见[协作流程](docs/frontend/pencil-representative-page-workflow.md)） |
| 分支、PR 与回灌 | [分支与 PR 治理 ADR](docs/adr/0001-branch-and-pr-governance.md) |
| 文档拆分、索引和篇幅 | [文档篇幅治理](docs/guide/document-governance.md) |
| 文档编写标准、元数据与 A/B/C 同步 | [文档编写标准](docs/STANDARDS.md) |

## 协作与推进规则

- 开工前核对 `git status`、分支、暂存区与已有改动，保护脏工作区并保留任务范围外内容，不用 `reset` / `checkout` 制造干净起点。
- **项目生命周期口径**：以[当前进行中](docs/planning/current.md) frontmatter 的 `projectLifecycle` 为准（`active` 持续迭代、`maintenance` 观察维护且不停止迭代、`paused` 外部阻塞暂缓、`frozen` 整仓只读）。**仅 `frozen` 锁定整仓只读**；`maintenance` / `paused` 期间仓库治理、文档维护、缺陷修复与所有者安排的新功能照常推进，且**不得因发布正式版或阶段收口自行切换生命周期**。
- 两级方案确认：需求明确且不触及架构、契约、安全、依赖或硬件/许可边界时直接实施。
- 仅在只读任务、存在实质歧义或触及高风险边界时，先完成独立只读查证，再一次性集中列出方案与待确认项。
- 遇到无法确定、需要项目所有者决策的事项时，提出问题的同时须附带推荐方案或建议及简短理由。
- 优先根因修复，不做无关重构或无收益抽象。
- 未要求提交时只交付本地差异与验证结果，不自动 commit；用户可一次授权整条“精确提交 → 推 `dev` → PR → 合入 `master` → 快进回流 `dev`”原子流。
- 默认不把 push、PR 或部署作为下一步建议，也不反复追问。

## 子代理调度

- 默认由主代理独立完成任务；仅当存在边界清晰、低耦合、可并行或适合独立验证的子问题时，才派发子代理。任务难度本身不是增派子代理的理由，难而耦合紧密的工作由主代理亲自推进。
- 每个子代理只承担一个明确的交付物，派发时说明目标、范围、输出格式和停止条件；需要写文件时，各子代理的写入范围不得重叠。
- 控制规模：简单任务不派；一般任务允许派 1～2 个；确有多个独立子问题时再并行派发 3～4 个，单轮任务最大并发不超过 5 个，如需更大并发可向用户申请增派；非用户明确要求不做多层嵌套。
- 子代理只回传结论、关键证据（文件路径与行号、命令或测试结果）、不确定性和未完成项；不回传原始日志、大段代码和探路过程。
- 主代理负责汇总、决策、写回和最终验收；子代理的结论须核对关键证据后方可采信。

## 操作与授权边界

### 可直接执行

- 任务范围内的文件读写、只读 Git 检查与代码检索。
- 默认在沙盒内执行构建、定向测试、类型检查、Lint、静态分析与文档检查。
- 仅绑定本机 `127.0.0.1` 的隔离联调服务，在事前说明命令、端口与影响后启动，且任务结束必须清理。

### 须事前说明并取得当次授权

历史会话与记录不延续授权，以下操作均须获得当前任务明确许可：

- 依赖安装或变更（`dotnet add package`、`npm install` / `update` / `ci`）与 lockfile 调整。
- 破坏性 Git、全局配置修改、远端写入（push / PR / 合并）、tag、Release 与部署。
- 面向外部网络、真实账号或持久数据的长驻服务，以及因沙盒权限、网络、证书或 PATH 限制所需的最小提权。

### P0 不可逾越红线

- 严禁未经当次授权自动 `git commit`、推远端、创建 PR、打 tag 或发布部署。
- 严禁借提权扩大任务授权范围，或沿用历史会话中的依赖与服务启动许可。
- 严禁对共享历史执行 `rebase`、`reset` 或 `force push` 伪造分支同步。

## 本项目长期边界与领域红线

- **技术栈与产品线**：后端 ASP.NET Core 10 + SQLSugar ORM + PostgreSQL（本地默认 SQLite）；前端 React 19 + Vite（Rolldown）+ TypeScript；正式产品线为 Web 与 Flutter Native（`clients/radish.flutter`），多端兼容与弃用边界见[前端多壳层策略](docs/frontend/shell-strategy.md)。
- **前端布局**：使用 npm workspaces（`radish.http`、`radish.client`、`radish.console`、`radish.ui`），`@radish/ui` 源码直连，`@radish/http` 为统一 API 与类型边界。
- **后端宿主与扩展**：.NET 业务与宿主项目集中于 `src/`（含 `Radish.Api`、`Radish.Gateway`、`Radish.Auth` 与只读自检/初始化 `Radish.DbMigrate`），测试项目位于 `tests/Radish.Api.Tests`，静态默认资产位于 `assets/defaults/`，Rust 扩展位于 `lib/radish.lib`。
- **后端分层红线**：`Common` 不依赖业务层；Repository 只返回实体，Service 映射 DTO / `Vo`，禁止直接使用 `_repository.Db.Queryable` / `_repository.DbBase.Queryable`。
- **Controller 与配置红线**：Controller 只注入 Service，不得返回匿名对象或暴露实体；配置仅允许 `appsettings.Shared.json`、宿主 `appsettings.json` 与本地不提交的 `appsettings.Local.json`。
- **前端调用与主题**：API 调用统一走 `@radish/http`（特例见规范）；环境变量以 `VITE_` 开头并通过 `env.ts` 访问；颜色走语义 token，`radish.client` 支持 `default / guofeng` 主题。
- **领域编码与异常基线**：`IService` / `BaseService`、软删除、`Vo` 命名与不吞错原则详见[开发规范](docs/architecture/specifications.md)。

## Git、验证与高频命令

- `dev` 是常态开发与集成分支，串行任务直接在 `dev` 开发与提交，不自动创建临时分支或 worktree；确需隔离或并行时统一使用 `agent/<topic>`。
- `master` 仅经 PR 合入（允许 merge / rebase，禁用 squash），合入后须先按 ADR 将最新 `origin/master` 回流 `dev`。
- 遵循 Conventional Commits，使用当前用户 Git 身份（提交信息不附 AI 署名，由钩子校验）；自有文本编码/换行（UTF-8 无 BOM / LF）、单文件篇幅与前端统一 `log` 工具等基线以[开发规范](docs/architecture/specifications.md)与本地门禁为准。
- 真实 Smoke 仅在专题/阶段验收或用户明确要求时执行，默认覆盖 PC 与 mobile；模块或进度变化时同批更新[项目架构与进度图](docs/architecture/architecture-map.html)，活跃开发周收尾按[同步细则](docs/guide/agent-collaboration.md#architecture-map-sync)复核。
- 单文件源码与文档体量由共享门禁 `.radish-size/check.sh`（`.radish-size/policy.tsv`）在 Git 钩子与 CI 强制约束（行数、UTF-8 字节数、最长单行与非空行平均字节数四维硬上限；存量超标文件只许缩小或持平，禁止压成长行规避）；仓库目录布局由 `.radish-layout/check.sh`（`.radish-layout/policy.tsv`）同步门禁。

```bash
npm run check:docs                 # 文档卫生、链接与 CLAUDE.md 指针检查
bash .radish-layout/check.sh --audit # 仓库目录结构规范检查
npm run validate:baseline:quick    # 快速类型检查、前端测试与合约自检
npm run validate:ci                # 本地复现 Repo Quality 最小门禁
git diff --check                   # 空白与冲突标记检查
```

## 入口文件维护

- 仅收录跨任务、跨阶段且须启动即生效的长期约束；阶段状态、临时门禁与批次事实归 `docs/` 真相源。
- `CLAUDE.md` 固定为指向本文件的精确 3 行 `@AGENTS.md` 指针，更新入口时只编辑 `AGENTS.md`。
- 本文件硬上限为 **300 行 / 20 KB**；改动后须运行 `npm run check:docs` 复核。
