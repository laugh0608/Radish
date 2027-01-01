---
maintenance: living
releaseTag: v27.1.1-release
productVersion: 27.1.1
imageTag: v27.1.1-release
---

# Radish 27.1.1 · 组织首版 Web 发布记录

**[v27.1.1-release](https://github.com/RadishIntelligence/Radish/releases/tag/v27.1.1-release) 于 2027-01-01 17:59:10（北京时间）正式发布，验收时为 GitHub Latest。** 发布提交为 [`d0a90dc7`](https://github.com/RadishIntelligence/Radish/commit/d0a90dc75e060dd708b59178012c7eaa6eef8e2a)。源码和五个公开镜像已交付。项目转入[长期维护与观察](../planning/current.md)，尚未部署本版长期实例。

## 从 26.8.1 升级

- **阅读与互动**。发现页增加“待解决优先”，修正圈子缩页、登录态分发和公开主页关系状态。社区徽章覆盖首次公开主题、回答采纳和 Wiki 贡献，农场支持从领种到收获。
- **登录与实例**。Web、Console 与 Flutter 在授权码交换超过 15 秒后可重新登录。Gateway 转发 OIDC 发现文档和 JWKS。普通 Web 同源会话、原生实例发现、Wiki 目录 API Key 和统一日志生产采集仍需按专题启用。
- **交付范围**。源码和 Web 的五个 Linux 镜像，API 包含对应架构的 Rust 图片扩展。Flutter 源码为 `27.1.1+1`，保留原构建号，不发布安装包、签名或商店版本。Tauri 保持弃用。移动端验证边界见[当前进行中](../planning/current.md)。

## 集成与试发

1. 以 `version.json` 同步 .NET、npm、Rust 和 Flutter。验证 Rust 自身包版本随 `Cargo.lock` 同步，第三方 Rust 锁定版本不变。旧预发布 `v26.8.2-test` 不移动。
2. [PR #80](https://github.com/RadishIntelligence/Radish/pull/80) 的合并提交为 `736c02f3`。[首次试发](https://github.com/RadishIntelligence/Radish/actions/runs/53104101253/job/164451207965)通过候选检查，前端运行镜像因 `CVE-2026-124747` 被 Trivy 拦截。`v27.1.1-test` 保留原标签及四个后端镜像，未创建 GitHub Release，禁止用于交付。
3. [PR #81](https://github.com/RadishIntelligence/Radish/pull/81) 将前端运行层限定为 Alpine 3.25，要求 `busybox`、`busybox-binsh`、`ssl_client` 至少为 `1.38.0-r12`。本地在 Linux amd64 和 arm64 复现 `1.38.0-r9`，定向更新到 `1.38.0-r13`，其他包未变。扫描门槛保持不变。
4. [集成检查](https://github.com/RadishIntelligence/Radish/actions/runs/53102415109)和[修复检查](https://github.com/RadishIntelligence/Radish/actions/runs/53107587180)各有 12 项成功、3 项跳过，均通过 `Candidate Quality`。两次均采用 merge commit 合入 `master`，随后快进回灌 `dev`。发布时两分支均指向 `d0a90dc7`。

## 最终验收

两次成功发布都从 `d0a90dc7` 独立执行[版本校验](../guide/version-governance.md)和发布工作流。下表时间均为 2027-01-01 北京时间，别名为验收时的结果。

| 标签与发布页 | 发布时刻 | GitHub 状态 | 镜像别名 | 工作流 |
| --- | --- | --- | --- | --- |
| [v27.1.1.0101-test](https://github.com/RadishIntelligence/Radish/releases/tag/v27.1.1.0101-test) | 16:55:52 | Pre-release，未占用 Latest | `test-latest` | [复验通过](https://github.com/RadishIntelligence/Radish/actions/runs/53110996624) |
| [v27.1.1-release](https://github.com/RadishIntelligence/Radish/releases/tag/v27.1.1-release) | 17:59:10 | 正式 Latest | `release-latest`、`latest` | [正式发布通过](https://github.com/RadishIntelligence/Radish/actions/runs/53117454713) |

- **回归与扫描**。两轮各 14 个任务成功、3 个跳过，无失败。两次后端回归均为 5,371 项通过、102 项条件跳过、0 项失败。每轮五份 Trivy 报告针对 `linux/amd64`，High、Critical 和例外放行均为 0。
- **匿名读取**。逐包核对固定标签与同轨别名的 OCI 索引摘要，均与 CI 推送值一致。每轮读取五个镜像的 `linux/amd64` 和 `linux/arm64` 子清单与配置，验证摘要、架构、来源仓库、版本及提交。
- **正式镜像内容**。匿名流式下载正式版两个架构的镜像层，118 个层引用去重后共 77 层、816,538,133 字节，全部通过长度与 SHA-256 校验。复验版仅核对索引、清单和配置。生产启动、升级与回滚另行验收。

[本地回归](#regression)涵盖登录与数据库恢复。[组织迁移与交付清单](../planning/organization-transfer.md#组织权限与分支保护)记录五包公开及组织设置恢复结果。

<a id="image-digests"></a>

## 正式镜像与 OCI 索引摘要

| 固定镜像 | 双架构索引摘要 |
| --- | --- |
| `ghcr.io/radishintelligence/radish-dbmigrate:v27.1.1-release` | `sha256:4ac7da15a64c60c6a887b8e953ea4b8e3a41a15005542577c9e90c47fd1b152b` |
| `ghcr.io/radishintelligence/radish-api:v27.1.1-release` | `sha256:3b1f3a270c3d372b8f0911054fa4cab307be941bba9725beb6fec270bc338943` |
| `ghcr.io/radishintelligence/radish-auth:v27.1.1-release` | `sha256:f10c63ceef4590730fa836a01f84622a1481225b6d4abcd0416fa40d787b2bf1` |
| `ghcr.io/radishintelligence/radish-gateway:v27.1.1-release` | `sha256:4a1fe97eb9658d204c8f9ad1a69b9fe59e50a0aaba8a897b11995cbac217f524` |
| `ghcr.io/radishintelligence/radish-frontend:v27.1.1-release` | `sha256:b9b72c852c5c3cdebe414ddbae8df428b4e28cd7929d3cea67cfbafb8a49d3e1` |

<details>
<summary>复验版索引摘要，仅供核对测试发布</summary>

| 固定镜像 | 双架构索引摘要 |
| --- | --- |
| `ghcr.io/radishintelligence/radish-dbmigrate:v27.1.1.0101-test` | `sha256:1186a1a774e6e020ab3e9ca9247deb770f6b753d2e9e28e7ec73bf6e721fe82a` |
| `ghcr.io/radishintelligence/radish-api:v27.1.1.0101-test` | `sha256:b98c619759fdd5dfd4f34455552a3e615a53d7da00b39bd06e981e70a98754f3` |
| `ghcr.io/radishintelligence/radish-auth:v27.1.1.0101-test` | `sha256:36f9c4b3a42ea218ef1b8e857bfb50724abcf240906a462208baf978ec023840` |
| `ghcr.io/radishintelligence/radish-gateway:v27.1.1.0101-test` | `sha256:a712d1600f0276f5478eee68fc650c8d65c4bfc74fe5f04f20f70abfed5b8e3a` |
| `ghcr.io/radishintelligence/radish-frontend:v27.1.1.0101-test` | `sha256:f9d80acda5a28e70f0c655c79c59c8b19fa0469045580ff04b3b7de0659c72fe` |

</details>

<a id="regression"></a>

## 候选回归

- 修复后在隔离的 Linux arm64 前端镜像启动静态服务，Web、Console、两端入口脚本和运行时配置均返回 200，`/console` 返回 308 至 `/console/`。13 项部署契约和 4 项静态服务器测试复验通过。
- 本地通过版本契约和 TestFlight 预检自测 10 项、身份专题 64 项、全量前端 Lint、快速基线、Web 与 Console 生产构建。四个前端工作区 896 项测试、13 项部署契约通过。Vite 的大块提示保留。
- 生产依赖升级到 [react-router 8.5.1](https://github.com/advisories/GHSA-qhgm-jj2j-75wj)、[es-toolkit 1.53.1](https://github.com/advisories/GHSA-mc5p-3gj7-h877)、[ws 7.5.16](https://github.com/advisories/GHSA-25qv-j4h4-x525)。`npm run check:dependency-security` 复查 npm 生产依赖和 NuGet 直接及传递依赖，High / Critical 均为 0。[i18next 中危公告](https://github.com/advisories/GHSA-6jcc-5g8w-32mx)涉及跨主版本更新，保留独立评估。
- npm 生产审计保留 i18next 和 react-i18next 两项关联中危。含开发依赖的前端构建审计共报 19 项（低危 1、中危 11、高危 6、严重 1），后续按依赖范围单独评估。两次审计范围重叠，计数不相加。
- 本地 `validate:candidate` 通过，后端 5,313 项通过、160 项跳过、0 失败。测试进程设置 `DOTNET_HOSTBUILDER__RELOADCONFIGONCHANGE=false`。依赖调整后再次执行前端 Lint、快速基线、生产构建和浏览器联验。
- 隔离 SQLite 上 `doctor → apply → verify → doctor` 通过。三宿主健康检查、OIDC 元数据和签名公钥核对通过。匿名受保护接口返回 401，不存在的帖子返回脱敏 404。
- 本地 Release 构建经 Gateway 在 Chromium 桌面 1920×1080 和移动 390×844、DPR 3 上验证。Web 的发现、论坛、Docs、登录返回圈子和刷新通过。Console 完成管理员授权、回跳、刷新和用户、角色、订单、设置检查。四次登录各换码一次。外部 Iconify 请求被隔离，未验外网图标。HTTP/2 探针六次均返回 200，同时观测到两条脱敏 I/O 事件，原因未明。HTTP/1.1 和浏览器阶段未复现。
- 隔离 PostgreSQL 16.16 从 `v26.8.1-release` 首次升级、重复执行、还原后再次升级，三次 `apply` 后独立 `verify` 均通过。既有迁移标识与校验和保持一致。Main 新增 025–030，Log 新增 023–024，Message 与 Chat 账本无新增。OpenIddict 新增 `AddWebAuthSessions` 和 `StoreWebSessionCredentials`，预置客户端保留。
- PostgreSQL 专题 58 项全部通过。全局角色和六库备份在全新实例上恢复，124 张表、812 行数据及序列一致，旧版独立校验通过。演练使用合成数据，Hangfire 为空库，仅覆盖其备份与恢复，未运行任务服务。

## 部署与回滚

- 部署本版时明确设置 `RADISH_IMAGE_REGISTRY=ghcr.io/radishintelligence`、`RADISH_IMAGE_TRACK=release`、`RADISH_IMAGE_TAG=v27.1.1-release`。旧配置缺省仍指向个人命名空间，升级前务必核对五个展开后的镜像及摘要。
- **先核对旧持久卷**。`Deploy/` 已改为 `deploy/`，默认数据和日志位于 `deploy/data`、`deploy/logs`。原 `DeployData`、`DataBases`、`Logs`、证书、密钥、附件和自定义挂载须按[部署指南](../deployment/guide.md#deployment-paths)逐项映射，保留原配置和数据，避免误启空库。
- 既有数据库按[生产编排](../guide/production-database-migration-deployment.md)先预检、停写和备份六库，再迁移和验证。正式维护窗口、目标实例、外部健康检查、回滚结果均未产生。
- 恢复以实例上一次验证可用的镜像摘要、配置和整批备份为准。历史版本 `ghcr.io/laugh0608` 与新组织包分开保留。迁移开始前可恢复旧应用，开始后保持停写，另行决定前滚或整批还原，禁止仅换镜像回退。
