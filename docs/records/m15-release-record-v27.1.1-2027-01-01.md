---
maintenance: living
releaseTag: v27.1.1-release
productVersion: 27.1.1
imageTag: v27.1.1-release
---

# Radish 27.1.1 · 组织首版 Web 发布记录

**2027-01-01 · [PR #80](https://github.com/RadishIntelligence/Radish/pull/80) · 未部署。** 本记录随候选提交，描述发布目标和放行条件。实际标签、时间和轨道以 [GitHub Releases](https://github.com/RadishIntelligence/Radish/releases) 为准。构建、扫描和推送结果见 [Docker Images](https://github.com/RadishIntelligence/Radish/actions/workflows/docker-images.yml)。

## 从 26.8.1 升级

- **阅读与互动**。发现页增加“待解决优先”，修正圈子缩页、登录态分发和公开主页关系状态。社区徽章覆盖首次公开主题、回答采纳和 Wiki 贡献，农场支持从领种到收获。
- **登录与实例**。Web、Console 与 Flutter 在授权码交换超过 15 秒后可重新登录。Gateway 转发 OIDC 发现文档和 JWKS。普通 Web 同源会话、原生实例发现、Wiki 目录 API Key 和统一日志生产采集仍需按专题启用。
- **交付范围**。源码和 Web 的五个 Linux 镜像，API 包含对应架构的 Rust 图片扩展。Flutter 源码为 `27.1.1+1`，保留原构建号，不发布安装包、签名或商店版本。Tauri 保持弃用。移动端验证边界见[当前进行中](../planning/current.md)。

## 版本、检查与交付

1. 以 `version.json` 同步 .NET、npm、Rust 和 Flutter。验证 Rust 自身包版本随 `Cargo.lock` 同步，第三方 Rust 锁定版本不变。旧预发布 `v26.8.2-test` 不移动。
2. 完成[批次回归](#regression)，确认 PR 最终提交的 `Candidate Quality` 通过。采用 merge commit，先将 `master` 快进回灌至 `dev`，再核对目标提交和标签占用。
3. [首次试发](https://github.com/RadishIntelligence/Radish/actions/runs/53104101253/job/164451207965)在 `736c02f3` 通过候选检查，前端运行镜像因 `CVE-2026-124747` 未通过 Trivy 策略。保留 `v27.1.1-test` 和已有产物，禁止将该批次用于交付。
4. 前端运行层限定 Alpine 3.25，要求 `busybox`、`busybox-binsh`、`ssl_client` 至少为 `1.38.0-r12`。本地使用首试基础镜像在 Linux amd64 和 arm64 复现 `1.38.0-r9`，定向更新到 `1.38.0-r13`，其他包未变。保留原扫描门槛。
5. 修复经 PR 合并回灌后，先用 `v27.1.1.0101-test` 验证五镜像、扫描、匿名读取和 Pre-release 轨道。同一修复提交的 `v27.1.1-release` 单独执行[版本校验](../guide/version-governance.md)和完整发布工作流，核验正式 Latest 及五个固定标签的索引摘要与双架构清单。

| 服务 | 组织镜像 |
| --- | --- |
| 数据库迁移 | `ghcr.io/radishintelligence/radish-dbmigrate:v27.1.1-release` |
| API | `ghcr.io/radishintelligence/radish-api:v27.1.1-release` |
| 认证 | `ghcr.io/radishintelligence/radish-auth:v27.1.1-release` |
| Gateway | `ghcr.io/radishintelligence/radish-gateway:v27.1.1-release` |
| 前端 | `ghcr.io/radishintelligence/radish-frontend:v27.1.1-release` |

<a id="regression"></a>

## 候选回归

- 修复后在隔离的 Linux arm64 前端镜像启动静态服务，Web、Console、两端入口脚本和运行时配置均返回 200，`/console` 返回 308 至 `/console/`。13 项部署契约和 4 项静态服务器测试复验通过。
- 本地通过版本契约和 TestFlight 预检自测 10 项、身份专题 64 项、全量前端 Lint、快速基线、Web 与 Console 生产构建。四个前端工作区 896 项测试、13 项部署契约通过。Vite 的大块提示保留。
- 生产依赖升级到 [react-router 8.5.1](https://github.com/advisories/GHSA-qhgm-jj2j-75wj)、[es-toolkit 1.53.1](https://github.com/advisories/GHSA-mc5p-3gj7-h877)、[ws 7.5.16](https://github.com/advisories/GHSA-25qv-j4h4-x525)。`npm run check:dependency-security` 复查 npm 生产依赖和 NuGet 直接及传递依赖，High / Critical 均为 0。[i18next 中危公告](https://github.com/advisories/GHSA-6jcc-5g8w-32mx)涉及跨主版本更新，保留独立评估。
- 本地 `validate:candidate` 通过，后端 5,313 项通过、160 项跳过、0 失败。测试进程设置 `DOTNET_HOSTBUILDER__RELOADCONFIGONCHANGE=false`。依赖调整后再次执行前端 Lint、快速基线、生产构建和浏览器联验。最终提交的组织验证结果见 [PR 检查](https://github.com/RadishIntelligence/Radish/pull/80/checks)。
- 隔离 SQLite 上 `doctor → apply → verify → doctor` 通过。三宿主健康检查、OIDC 元数据和签名公钥核对通过。匿名受保护接口返回 401，不存在的帖子返回脱敏 404。
- 本地 Release 构建经 Gateway 在 Chromium 桌面 1920×1080 和移动 390×844、DPR 3 上验证。Web 的发现、论坛、Docs、登录返回圈子和刷新通过。Console 完成管理员授权、回跳、刷新和用户、角色、订单、设置检查。四次登录各换码一次。外部 Iconify 请求被隔离，未验外网图标。HTTP/2 探针六次均返回 200，同时观测到两条脱敏 I/O 事件，原因未明。HTTP/1.1 和浏览器阶段未复现。
- 隔离 PostgreSQL 16.16 从 `v26.8.1-release` 首次升级、重复执行、还原后再次升级，三次 `apply` 后独立 `verify` 均通过。既有迁移标识与校验和保持一致。Main 新增 025–030，Log 新增 023–024，Message 与 Chat 账本无新增。OpenIddict 新增 `AddWebAuthSessions` 和 `StoreWebSessionCredentials`，预置客户端保留。
- PostgreSQL 专题 58 项全部通过。全局角色和六库备份在全新实例上恢复，124 张表、812 行数据及序列一致，旧版独立校验通过。演练使用合成数据，Hangfire 为空库，仅覆盖其备份与恢复，未运行任务服务。

## 部署与回滚

- 组织镜像验收后，部署端明确设置 `RADISH_IMAGE_REGISTRY=ghcr.io/radishintelligence`、`RADISH_IMAGE_TRACK=release`、`RADISH_IMAGE_TAG=v27.1.1-release`。旧配置缺省仍指向个人命名空间，升级前务必核对五个展开后的镜像及摘要。
- **先核对旧持久卷**。`Deploy/` 已改为 `deploy/`，默认数据和日志位于 `deploy/data`、`deploy/logs`。原 `DeployData`、`DataBases`、`Logs`、证书、密钥、附件和自定义挂载须按[部署指南](../deployment/guide.md#deployment-paths)逐项映射，保留原配置和数据，避免误启空库。
- 既有数据库按[生产编排](../guide/production-database-migration-deployment.md)先预检、停写和备份六库，再迁移和验证。正式维护窗口、目标实例、外部健康检查、回滚结果均未产生。
- 恢复以实例上一次验证可用的镜像摘要、配置和整批备份为准。历史版本 `ghcr.io/laugh0608` 与新组织包分开保留。迁移开始前可恢复旧应用，开始后保持停写，另行决定前滚或整批还原，禁止仅换镜像回退。
