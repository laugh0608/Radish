---
maintenance: frozen
---

# 项目文档分批整改与固定文档同步复核

2026-12-22 对照 `dev` 基线 `774d35fd` 与本地工作区。范围为现有文档、固定页文件头处理、检查脚本及对应测试。产品功能仍以[当前进行中](../planning/current.md)为准。

## 四批结果

| 批次 | 主要变化 | 验收边界 |
| --- | --- | --- |
| 1　纠正事实与操作 | [开发空库](../guide/getting-started.md#local-database-init)、[部署分流](../deployment/guide.md#deployment-paths)、[配置覆盖](../guide/configuration.md)与[框架分层](../architecture/framework.md)对照宿主和脚本。纠正通知回流、举报与申诉、购买意图和论坛写入说明 | 修复 6 处相对断链和 33 处本机盘符链接。保留原包 TLS 阻塞及真实评论无法定位的事实。未改业务规则或对外承诺页面 |
| 2　统一规划 | [路线图](../development-plan.md)给出阶段出口，[当前页](../planning/current.md)负责顺位，[七条专题线](../planning/topics.md)负责归属，[后置池](../planning/backlog.md)只列增量和触发条件 | F4-B 归通知，私聊与 C–F 归聊天。官方端点、平台分发和生产采集按各自条件判断。P3 与早期方案原址追溯 |
| 3　缩短入口 | [论坛总页](../features/forum-features.md)从 1,880 行收至 110 行。[记录入口](index.md)按日期分四个二级索引，模板、发行与专题另列。配置、Gateway、认证、验证基线和开发规范回到 600 行以内 | 基线 596 篇日期记录逐一归入二级索引，历史通知分卷经原专题入口可达。未改名、移动或删除旧页 |
| 4　加强检查与同步 | [检查范围](../guide/validation-baseline.md)扩至全仓 Markdown 相对链接、本机路径、固定页路径与 slug 冲突。[固定文档](../guide/document-system.md)同步时排除已识别且闭合的顶部元数据 | 存量未写 Frontmatter 可继续通过。源文件不回写，搜索仍使用标题、slug、摘要。在线手工文档、导入和发布脚本沿用原行为 |

## 提交前复核

按代码和文档的依赖关系拆成五次本地提交，前四次如下。第五次汇总路线、索引、架构图与本记录。

| 提交 | 复核与修正 |
| --- | --- |
| `b50d8dfb` | Wiki 固定页只在 `hero` 与 `features` 字段下识别嵌套键。修复前，三个未闭合头部用例均丢失了缩进标题或列表。修复后保留正文，首页与发布说明仍可提取。 |
| `0066efa4` | 区分数据库配置来源、只读诊断、已有库升级与空库首次管理员初始化，校准认证、租户接口和前端类型检查。 |
| `b0338db4` | 分开记录 Web 评论定位、登录回流和分享，校准购买键的生成时机与经验展示范围。[通知评估](../features/notification-center-deepening.md#flutter-forum-target)核对新旧响应、分组已读和两个共享 UI 入口，未修改 Flutter。 |
| `25289ee3` | 扩展全仓检查。补测嵌套列表、缩进代码、跨行链接与括号，并分出平台、公开导航两份回归清单。 |

## 可复核的证据

- `npm run check:repo-quality:changed`、`npm run check:repo-quality:candidate`、`npm run check:markdown-links:self-test`、`npm run check:repo-quality-contract`、`npm run check:version-contract` 与 `git diff --check`。11 项正反例自测涵盖未跟踪文档、代码示例、目录节点、路径归一化和 80 字符截断。
- 全仓 990 份 Markdown 的 3,237 个相对文件链接与独立语法树解析逐文件计数一致。从 `Docs/index.md` 可达全部 957 份文档。另查标题或显式 ID，并按同步器路径规则比对旧集合。原有 953 个 slug 均保留同一来源。新增 8 个对应 4 个日期索引、2 份验证清单、设计源入口和本记录，共 961 个，包含 6 个自动生成目录。架构图保留 168 个节点、19 个 .NET 工程与 51 条直接工程引用。
- 本次触及的固定页中，源码、仓库 README、非站内预览和机器证据使用仓库浏览链接，避免把站外文件解析成站内 slug 或未开放的资源。核对了 176 个 `blob/dev` 链接在本地 Git 中的 137 个目标。未向远端发请求，未修改静态资源权限。
- 对比基线文件字节，6 份正式发布记录、39 份 JSON / CSV 证据与 7 份 `.pen` 原件均未变。未对持久库中的在线 slug 做冲突排查，未实测浏览器渲染或部署后重同步。
- `dotnet build Radish.slnx --no-restore -c Debug --warnaserror` 通过。`dotnet test Radish.Api.Tests --no-build --no-restore --filter 'FullyQualifiedName~Wiki'` 通过 132 项，跳过 6 项 PostgreSQL 用例。修复前已复现三类摘要错误。隔离夹具验证标题、摘要、正文、目录、版本、搜索、再次同步、链接重写、未闭合文件头和原文保留。没有替代真实数据库或设备验收。
- 初次沙盒内全量未完成，遇到临时证书钥匙串错误和日志用例挂起。授权复跑的证书 17 项与日志 24 项通过。提交前另获全量复核授权，使用现有构建在沙盒外执行 `dotnet test Radish.Api.Tests --no-build --no-restore --blame-hang --blame-hang-timeout 120s --blame-hang-dump-type none`。共 5,468 项，通过 5,309 项，失败 0 项，跳过 PostgreSQL 57 项、Redis 54 项和 Valkey 48 项。定向结果不与全量重复累加。

## 继续维护

1. 仍有 12 篇超过建议篇幅，未触发硬上限。两篇历史周志保留日期入口。论坛投票、表情、统一日志契约和日志手册按原章节查阅，后续按触达范围拆出历史或长示例。Console 两份材料、萝卜币前端评审、萝卜坑路线和商城两份长期参考保留历史用途。
2. [用户承诺](../guide/user-commitments.md)与公开 `/legal` 的举报目标列表仍有差异。调整对外文案时单独复核。Flutter 评论通知、正式签名与生产开关均未因本次整理放行。
3. 以后若移动固定页，先对照新旧 slug、原锚点、脚本读取路径、发布字段与恢复方式。单次集合检查不能检测跨版本消失或替代目标是否正确。
