# Radish

<p align="center">
  <img src="./docs/images/RadishAcg-256.png" alt="萝卜娘" width="256">
</p>

Radish 是面向小规模兴趣与创作者群体的现代社区产品。它以帖子、评论和问答承载内容生产与讨论，以聊天、关注和通知形成复访闭环，以 Docs 沉淀可长期阅读的知识；宠物、经验、资产和商城是可选激励层，不取代社区主轴。

正式产品只保留 Web / Flutter Native 两条产品线：Web-first 覆盖 PC 与 mobile 浏览器的公开浏览、登录参与和私域复访；Flutter 次级覆盖原生 PC / mobile 安装包，mobile-first、desktop stage-gated；WebOS 只保留历史兼容，Tauri 正式弃用。技术实现基于 ASP.NET Core 10 + SQLSugar + PostgreSQL、React 19 + Vite + TypeScript，以及 Flutter。

## 当前状态

**发布后观察与维护（`projectLifecycle: maintenance`，持续按需迭代）**。组织首个 Web 正式版 [v27.1.1-release](https://github.com/RadishIntelligence/Radish/releases/tag/v27.1.1-release) 已发布。项目正常维护缺陷与安全，并根据真实使用反馈与规划持续开发新功能。Flutter Native 已验证的范围按平台保留，真机、签名和分发仍需各自验收。

- [当前进行中](docs/planning/current.md)：即时顺位、各平台成熟度、候选版本、最近发布与停止线的唯一详细入口。
- 五个公开镜像支持 Linux amd64 和 arm64。部署前请核对[组织镜像地址、摘要与升级说明](docs/records/m15-release-record-v27.1.1-2027-01-01.md)。旧克隆的远端更新方法见[组织迁移与交付清单](docs/planning/organization-transfer.md)。
- [开发路线图](docs/development-plan.md)：产品定位、阶段目标与 Web / Native 分工。
- [工程改进候选](docs/planning/engineering-improvement-candidates.md)：全面审阅后待确认的改进范围与完成标准。
- [验证基线](docs/guide/validation-baseline.md)：快速、完整和宿主检查入口，以及当前已知覆盖限制。

欢迎用 Issue 提交可复现的问题和真实使用场景。请按[安全策略](SECURITY.md)私下报告安全问题。长期实例由项目所有者另行部署，后续根据运行故障和使用反馈决定改进顺序。

## 技术栈

- **后端**：ASP.NET Core 10、SQLSugar、FluentValidation、Serilog
- **数据库**：PostgreSQL 16（本地开发可用 SQLite）
- **前端**：React 19、Vite (Rolldown)、TypeScript
- **测试**：xUnit + Shouldly（后端）、`node --test` + TypeScript 类型检查 + `HttpTest`（前端 / 联调资产）
- **容器化**：已提供 `src/Radish.DbMigrate / src/Radish.Api / src/Radish.Auth / src/Radish.Gateway / Frontend` 五个 Dockerfile，以及本地容器验证 `deploy/docker-compose.local.yaml` 与部署态 `deploy/docker-compose.yaml`

## 快速开始

### 前置要求

- .NET 10 SDK
- Node.js 24+
- PostgreSQL 16+ （或使用默认的 SQLite）

### 启动项目

第一次运行请先按[快速开始](docs/guide/getting-started.md)安装前端依赖，并确认目标是本地开发库。新库在启动服务前先执行 [`Radish.DbMigrate apply`](docs/guide/getting-started.md#local-database-init)。已就绪的库可直接选择对应平台的启动脚本，菜单 `10` 启动全部服务。

```bash
pwsh ./start.ps1    # Windows / PowerShell
./start.sh          # Linux / macOS
```

分开启动、端口检查和故障定位见[本地运行与排障](docs/guide/operations-runbook.md)。

启动后常见入口：
- **Gateway 门户**：https://localhost:5000/server  （服务状态）
- **纯 Web 默认入口**：https://localhost:5000/        （普通浏览器默认进入 `/discover`）
- **Web 功能地图**：https://localhost:5000/workbench  （正式 Web 功能总入口）
- **WebOS 历史入口**：https://localhost:5000/desktop  （保留桌面工作台能力）
- **固定文档源**：`docs/`                              （仓库内固定项目文档）
- **文档应用**：https://localhost:5000/docs  （浏览固定文档与在线文档）
- **API 文档（Scalar）**：https://localhost:5000/scalar  （Gateway 转发到 Radish.Api 的 `/scalar`，`/api/docs` 作为旧路径已重定向到 `/scalar`）
- **控制台（radish.console）**：https://localhost:5000/console

如需直连后端服务（仅用于本机调试，下游服务不直接对外暴露）：
- **后端 API（内部调试）**：http://localhost:5100
- **API 文档（直连）**：http://localhost:5100/scalar
- **前端 dev**：http://localhost:3000
- **Console dev**：http://localhost:3100

### 常用命令

```bash
# 后端开发
dotnet watch --project src/Radish.Api                                        # 热重载
dotnet test tests/Radish.Api.Tests                                           # 运行测试
dotnet build Radish.slnx -c Debug                                            # 构建解决方案
dotnet run --project src/Radish.DbMigrate/Radish.DbMigrate.csproj -- doctor  # 只读检查 DbMigrate 环境
dotnet run --project src/Radish.DbMigrate/Radish.DbMigrate.csproj -- verify  # 严格只读检查

# 前端开发（在根目录按 npm workspace 执行，避免子目录依赖解析漂移）
npm run dev:frontend                        # 启动 radish.client（等价于 --workspace=radish.client）
npm run dev:console                         # 启动 radish.console（等价于 --workspace=radish.console）
npm run build --workspace=radish.client     # 生产构建
npm run lint --workspace=radish.client      # 代码检查
npm run test --workspace=radish.client      # 当前前端测试脚本
npm run type-check --workspace=@radish/ui   # UI 组件库类型检查
npm run lint --workspace=@radish/ui         # UI 组件库代码检查
```

在当前仓库环境中，若本机 `dotnet` 受用户目录、NuGet 审计或并发还原影响，优先使用根目录脚本包装命令：

```powershell
powershell -ExecutionPolicy Bypass -File scripts\dotnet-local.ps1 build Radish.slnx -c Debug
powershell -ExecutionPolicy Bypass -File scripts\dotnet-local.ps1 test tests/Radish.Api.Tests
```

当前更推荐的统一验证入口是：

```bash
npm run validate:baseline:quick
npm run validate:baseline
npm run validate:baseline:host
```

### 仓库文本规范

- 仓库自有文本文件默认使用 `UTF-8` 无 `BOM`
- 默认使用 `LF`；`*.sln`、`*.slnx`、`*.ps1`、`*.psm1`、`*.psd1`、`*.bat`、`*.cmd` 使用 `CRLF`
- 保持文件末尾换行；Markdown 以外的文本避免尾随空格
- 规则来源：仓库根 `.editorconfig`、`.gitattributes` 与 `scripts/check-repo-hygiene.mjs`
- 日常改动后优先运行 `npm run check:repo-hygiene:changed`；做历史文本治理时再运行 `npm run check:repo-hygiene`

### 配置文件约束

- 共享默认配置：根目录 `appsettings.Shared.json`
- 宿主默认配置：各宿主自己的 `appsettings.json`
- 本地覆盖配置：各宿主自己的 `appsettings.Local.json`（仅本地使用，禁止提交）
- 禁止新增或提交这三种之外的 `appsettings.*.json` 配置文件；部署差异统一通过 `appsettings.Local.json` 或环境变量覆盖

## 项目结构

```
Radish/
├── docs/                            # 📚 固定项目文档（开发规范、架构设计、部署指南等）
├── assets/defaults/                 # 🖼️ 随版本发布的静态默认头像、站点图标与商城默认图
├── clients/radish.flutter/          # 📱 Flutter Native（移动优先，桌面分阶段建设）
├── frontend/radish.client/          # ⚛️ React 正式 Web 应用（含 WebOS 历史兼容入口）
├── frontend/radish.console/         # 🎛️ 管理控制台前端
├── frontend/radish.ui/              # 🎨 UI 组件库（共享组件、Hooks、工具函数）
├── frontend/radish.http/            # 🌐 统一 API 与类型边界
├── lib/radish.lib/                  # 🦀 Rust 原生扩展（图片处理 ABI 等）
├── src/
│   ├── Radish.Gateway/                              # 🚪 API 网关（YARP 反向代理）
│   ├── Radish.Api/                                  # 🌐 ASP.NET Core API 宿主
│   ├── Radish.Auth/ (+ Persistence / Migrations.*)  # 🔐 OIDC 认证服务器（OpenIddict）
│   ├── Radish.DbMigrate/                            # 🗄️ 数据库迁移与初始化工具
│   ├── Radish.{Service,IService}/                   # 💼 应用服务层与接口契约
│   ├── Radish.{Repository,IRepository}/             # 💾 SQLSugar 数据访问层与接口契约
│   ├── Radish.{Core,Model,Shared}/                  # 🏛️ 领域模型、实体、DTO/Vo 与共享常量
│   └── Radish.{Common,Extension*,Infrastructure}/   # 🔧 通用工具、扩展与基础设施
├── tests/Radish.Api.Tests/          # 🧪 单元测试
├── deploy/                          # 🚀 Compose 与生产发布编排
├── scripts/                         # ⚙️ 仓库验证与工程脚本
├── tools/                           # 🛠️ 独立构建/验证辅助工具工程
├── third_party/nuget/               # 📄 随包开源许可证与归属声明
└── Radish.slnx                      # 📁 解决方案文件
```

> 注：已正式弃用的 Tauri 桌面历史壳层已归档至仓外 `../HistoricalAssets/Radish/radish-tauri/`；本地运行态 SQLite 与上传文件位于被 `.gitignore` 忽略的 `DataBases/` 目录。

## 文档导航

完整的固定项目文档现位于 `docs/` 目录：

### 核心文档
- 📘 [**开发规范**](docs/architecture/specifications.md) - 目录职责、分层依赖、代码约定
- 📗 [**架构设计**](docs/architecture/framework.md) - 技术选型、分层架构、数据持久化
- [**项目架构与进度图**](docs/architecture/architecture-map.html) - 在本地浏览器展开模块、查看交付阶段和上下游
- [**专题索引**](docs/planning/topics.md) - 按能力查找专题、子专题与验收依据

- 📗 [**前端多壳层策略**](docs/frontend/shell-strategy.md) - 公开内容、桌面工作台与 Flutter 客户端分工
- 📓 [**当前进行中**](docs/planning/current.md) - 当前正式主线与并行维护项
- 📔 [**已完成摘要**](docs/planning/archive.md) - 第一开发阶段与历史里程碑收口
- 📕 [**开发日志**](docs/changelog/) - 按月份/周记录的开发历程
- ✅ [**验证基线**](docs/guide/validation-baseline.md) - 当前统一验证入口、分层使用建议与边界说明

### 专项文档
- 🔐 [**认证与权限**](docs/guide/authentication.md) - OIDC 认证流程与权限体系
- 🎨 [**前端设计**](docs/frontend/design.md) - 正式 Web、Flutter 与历史兼容壳层的设计边界
- 🚪 [**Gateway 服务网关**](docs/guide/gateway.md) - 统一服务入口与路由转发
- 🚀 [**部署指南**](docs/deployment/guide.md) - 容器化、CI/CD、生产部署
- [**生产数据库迁移与发布编排**](docs/guide/production-database-migration-deployment.md) - 生产固定与发布记录匹配的 `v*-release` 镜像。仅[首次空环境](docs/deployment/guide.md#deployment-paths)可直接启动 Compose，已有生产库升级使用 `deploy/deploy-production.sh`。
- 🧩 [**文件上传设计**](docs/features/file-upload-design.md) - 文件上传与图片处理方案
- 🦀 [**Rust 扩展**](docs/guide/rust-extensions.md) - radish-lib 使用指南

### 前端文档
- 🎨 [**UI 组件库**](docs/frontend/ui-library.md) - @radish/ui 入口文档
- 🧱 [**组件说明**](docs/frontend/components.md) - 组件与用法说明
- ⚡ [**快速参考**](docs/frontend/quick-reference.md) - 常用 API 速查表

### 其他资源
- 📖 [**文档首页**](docs/index.md) - 文档地图与推荐阅读路径
- 🤝 [**贡献指南**](CONTRIBUTING.md) - 参与项目开发、提交与验证的公开指引
- 🔐 [**安全策略**](SECURITY.md) - 安全漏洞的私下报告与协调披露流程
- 🧭 [**社区行为准则**](CODE_OF_CONDUCT.md) - Issue、Pull Request 与评审中的协作边界
- 🤖 [**AI 协作规则**](AGENTS.md) - AI 协作者的项目执行约束
- 🤖 [**AI 开发助手配置**](CLAUDE.md) - Claude Code 工作指南

## 关键特性

### 后端架构
- ✅ **分层架构**：清晰的职责分离（API → Service → Repository → Database）
- ✅ **多租户支持**：字段级、表级、库级三种隔离模式
- ✅ **认证授权**：JWT + OIDC（OpenIddict）+ 基于角色的 API 权限控制
- ✅ **日志系统**：Serilog 结构化日志 + SQL 审计日志
- ✅ **缓存策略**：Redis / 内存缓存自动切换
- ✅ **AOP 拦截**：服务层自动日志、事务、异常处理
- ✅ **API 网关**：YARP 反向代理，统一入口和路由

### 前端架构
- ✅ **Web-first 体验**：React 19 同时承接 PC / mobile 正式 Web，`/desktop` 保留 WebOS 历史兼容
- ✅ **UI 组件库**：`@radish/ui` 共享组件、Hooks 与设计 token
- ✅ **npm Workspaces**：monorepo 管理，组件热更新
- ✅ **TypeScript**：完整的类型定义和类型安全
- ✅ **Vite (Rolldown)**：极速构建和热模块替换

### 其他特性
- ✅ **Rust 扩展**：预留高性能原生模块支持
- ✅ **统一文档系统**：`docs/` 固定文档 + 正式 Web 公开阅读 / 作者态 + Markdown 导入导出链路

## 配置说明

### 数据库配置

本地默认使用 SQLite 和内存缓存。初始化由 `Radish.DbMigrate` 完成。切换数据库前先核对[数据库连接](docs/guide/database-connection.md)、[OpenIddict 存储](docs/guide/authentication-openiddict-database.md)及迁移工具与各宿主的实际配置。

### 环境变量

共享默认值、本地覆盖、环境变量优先级和各组件的配置键见[配置管理](docs/guide/configuration.md)。

## 开发规范要点

- **先写接口，再写实现**：遵循 IService/IRepository 契约模式
- **实体不出仓储层**：Service 层必须将实体映射为 DTO/ViewModel
- **Controller 不直接访问 Repository**：所有数据访问通过 Service 层
- **配置统一读取**：使用 `AppSettings.RadishApp()` 或 `IOptions<T>`
- **日志使用 Serilog 静态方法**：避免注入 `ILogger<T>`（除非框架要求）

完整规范详见 [architecture/specifications.md](docs/architecture/specifications.md)。

## 发版流程

根目录 `version.json` 维护产品版本与 Flutter 构建号。按[版本与发布标识治理](docs/guide/version-governance.md)同步生成字段、确认候选和发布记录，依[分支与 PR 治理](docs/adr/0001-branch-and-pr-governance.md)完成合并与回灌。合并、打 tag 与部署分别决策。

## 贡献

欢迎提交 Issue 和 Pull Request！

参与前请阅读[贡献指南](CONTRIBUTING.md)与[社区行为准则](CODE_OF_CONDUCT.md)。安全漏洞不要创建公开 Issue，请按[安全策略](SECURITY.md)私下报告。

提交 Pull Request 时，请确保改动符合[开发规范](docs/architecture/specifications.md)，执行并如实记录与风险匹配的验证；重大变更还应同步更新对应专题文档。分支、提交、验证和许可证边界以贡献指南为准。

## 许可

DaBaiLuoBo(laugh0608) 保留所有代码权利，详见 [LICENSE](LICENSE)。

## 相关链接

- [Docs 文档目录](docs/README.md) - 固定项目文档入口
- [贡献指南](CONTRIBUTING.md) - 贡献流程、分支治理与验证要求
- [安全策略](SECURITY.md) - 安全问题范围与私下报告渠道
- [API 文档](https://localhost:5000/scalar) - Scalar 交互式文档（推荐通过 Gateway 访问，内部由 Radish.Api 提供 `/scalar`，旧 `/api/docs` 路径仅做重定向兼容）
- [开发计划](docs/development-plan.md) - 迭代规划与里程碑
