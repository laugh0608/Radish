---
maintenance: living
---

# 开发框架说明

接手功能时先找[能力专题](../planning/topics.md)，再沿本页定位调用链、模型和验收入口。系统拓扑见[架构总览](overview.md)，强制约束见[开发规范](specifications.md)。直接编译引用以 `Radish.slnx` 和各项目 `.csproj` 为准，仓库中的 `Docs/architecture/architecture-map.html` 提供离线关系图。

## 技术与架构基线

| 入口 | 负责的事情 | 维护位置 |
| --- | --- | --- |
| `Radish.Gateway` | ASP.NET Core 10 门户与 YARP 路由，聚合健康状态，转发 Web、Console、API、OIDC 发现和授权端点 | [路由与代理](../guide/gateway.md) |
| `Radish.Auth` | OpenIddict 身份与登录、令牌、同意页。持久化在 `Radish.Auth.Persistence`，数据库迁移按 SQLite 与 PostgreSQL 分工程 | [认证](../guide/authentication.md) · [存储](../guide/authentication-openiddict-database.md) |
| `Radish.Api` | 版本化 Controller、Hub、授权策略、异常边界、OpenAPI 与 Scalar | [接口索引](../guide/api-index.md) |
| `Radish.DbMigrate` | 初始化、迁移、基础数据和只读检查 | [数据库](../guide/database-overview.md) · [生产迁移](../guide/production-database-migration-deployment.md) |
| `Frontend/` | React 19、Vite、TypeScript。两个独立 SPA 和两个共享工作区 | [前端设计](../frontend/design.md) |
| `Clients/radish.flutter` | Flutter Native，按平台处理实例、浏览器认证回调、安全存储和生命周期 | [客户端连接](../frontend/client-server-connection-plan.md) |
| `Lib/radish.lib` | Rust 原生扩展、图片处理与跨平台产物 | [接入与验证](../guide/rust-extensions.md) |

### 本地启动脚本

按[快速开始](../guide/getting-started.md)检查现有环境、配置和目标库。空开发库先 `doctor`、再 `apply`，需要演示用户时另按种子说明执行。使用已有库时先确认迁移状态。启动脚本 `start.sh` / `start.ps1` 的菜单与手动启动路径见[运行手册](../guide/operations-runbook.md)。生产升级使用与发布记录对应的产物和独立停写、备份、恢复步骤。

### 分层视图

以读取帖子为例，`GET /api/v1/Post/GetList` 进入 `PostController`，服务通过仓储获取实体、执行可见性规则并映射结果。客户端通过共享契约读取公开标识、分页与错误信息。下表区分业务调用与工程职责。

| 项目 | 接入点与边界 |
| --- | --- |
| `Radish.Model` | `Models`、`DtoModels`、`ViewModels` 等分别承载实体、传输输入和对外视图。检查软删除、租户字段和序列化名称 |
| `Radish.IRepository` / `Radish.Repository` | 仓储契约与实现。通用查询复用基类，复杂联表或专属优化进入实体仓储，向服务返回实体 |
| `Radish.IService` / `Radish.Service` | 定义用例、资格、事务、幂等和失败恢复，映射 DTO / Vo。禁止绕过仓储直接访问数据库 |
| `Radish.Infrastructure` | SqlSugar、连接路由与多租户基础设施 |
| `Radish.Common` / `Radish.Shared` | 通用工具与共享基础定义，Common 不依赖内部业务层 |
| `Radish.Extension` / `Radish.Extension.Log` | 集中注册宿主扩展与日志能力，按宿主核对实际引用 |
| `Radish.Core` | 保留工程，当前 `RadishCore` 为空。业务用例进入服务层 |
| `Radish.Api.Tests` | xUnit 测试，按改动选择服务、仓储、接口或跨层回归 |

## 接入一个业务用例

1. **确定范围**　从[当前计划](../planning/current.md)和对应专题确认用户目标、适用端、可见性、失败恢复与验收环境。涉及契约或运行时边界时先确认范围。
2. **先定义接口**　简单 CRUD 优先使用 `IBaseService<TEntity, TVo>`。涉及多表写入、资格或复杂查询时，定义专用 IService、DTO、Vo 和必要的 IRepository。参照[基础服务与仓储](base-service-repository-guide.md)。
3. **实现可靠写入**　按租户和操作者判断权限，明确版本冲突、超时重试、重复操作和外部副作用。依照[可靠写操作](../guide/write-operation-reliability-governance.md)选用已有机制。
4. **接入宿主**　检查服务注册、版本路由、授权、错误与本地化。Controller 只注入服务，禁止直接返回实体或匿名对象。OpenAPI 与消费端类型一起核对。
5. **接入消费者**　Web 在 `@radish/http` 统一 API 和类型，保留长 ID 字符串精度。Native 另核实例归属、登出、迟到响应及旧服务端兼容。
6. **分层验证**　用[验证基线](../guide/validation-baseline.md)选择静态检查、定向测试和候选回归。成组验收再按[浏览器 Smoke](../guide/browser-smoke.md)和各平台专题取证，按[文档标准](../STANDARDS.md)同步状态。

## 身份语义与公开标识

登录凭证、展示名、公开句柄和内部 ID 分开处理。业务从 `CurrentUser` / `ICurrentUserAccessor` 读取身份，旧 Claim 兼容集中在标准化入口。公开路由按对象契约使用 PublicId，历史数字 ID 保留字符串精度。参见[用户身份](user-identity-semantics.md)、[Claim 收敛](identity-claim-convergence.md)、[标识与联邦方向](id-and-federation-roadmap.md)。

## 数据与持久化策略

- 本地默认 SQLite，PostgreSQL 另做目标库验证。业务库按 SqlSugar 连接与[租户隔离](tenant-isolation.md)处理，Auth 存储独立迁移。配置加载与覆盖顺序见[配置管理](../guide/configuration.md)。
- 实体变化、迁移登记、旧库升级、重复执行、自检与恢复按[结构变更](../guide/database-schema-change-governance.md)复核。绝对时刻、业务日和 `DateOnly` 见[时间语义](../guide/time-semantics.md)。
- 缓存使用既有抽象。分布式协调与热点优化需要具体证据，见[缓存治理](../planning/redis-cache-governance.md)。异步任务的重试和迟到处理见[后台任务](../guide/hangfire-scheduled-jobs.md)。
- [固定文档](../guide/document-system.md)从 `Docs/` 文件生成，在线草稿和一次性导入副本由数据库维护。文件路径会影响站内 slug。

## 前端架构与规范

`radish.client` 默认提供正式 Web，`/workbench` 是功能导航，`/desktop` 仅维护历史兼容。`radish.console` 使用独立路由与权限。两个 SPA 共享 `@radish/http` 和源码直连的 `@radish/ui`。环境变量通过 `env.ts` 访问，主题使用语义 token。详见[壳层策略](../frontend/shell-strategy.md)与[视觉主题](../frontend/visual-theme-spec.md)。

## 实时交互（SignalR）

[聊天](../features/chat-app-index.md)与[通知](../guide/notification-center.md)按各自契约处理重连、已读和权限。Web 通知依赖服务端摘要与 revision 对账，Flutter 最近通知使用同一收件箱的首屏、论坛目标与单组已读，[真实评论回流](../features/notification-center-deepening.md#flutter-forum-target)按平台验收。

## DevOps 与运维基线

先查[日志与诊断](../guide/logging.md)、健康状态和数据库自检，再按[发布标识](../guide/version-governance.md)匹配源码、镜像与[发布记录](../records/index.md)。[部署指南](../deployment/guide.md)区分开发、测试与生产。隔离候选结果只覆盖记录所列环境。
