---
maintenance: living
status: open
---

# 组织迁移与交付清单

**当前只完成本地准备。** 计划将 `laugh0608/Radish` 转移至 `RadishIntelligence/Radish`。建议先转移原仓库，再在组织内验证 PR 和测试发布。正式版和长期实例各自验收。此清单不授权任何远端写入或部署。

## 本地核对结果

2027-01-01 本地盘点以 `dev@a1ed8b6f` 为基线。按当时本地跟踪引用，`origin/dev` 为 `962a29dc`，`origin/master` 为 `d83c8ffb`，本地分别领先 5 和 39 个提交。该快照不含本次收尾差异，不能代替操作当日的远端核对。

- **PR 范围**含目录调整和认证修复。按上述 `master` 与 `dev` 两个提交执行变更识别，命中后端与身份专题。不能按最后一批文档和部署测试的检查结果跳过两项验收。
- **资产复核**触发 10 MiB 提醒。按该段历史中的 Git 对象去重，65 份二进制内容共 22,464,369 字节，64 份在原 `master` 已存在，含移动目录的 Noto 字体。新增 4,203 字节为 `3bf6df8f` 轮换的本地开发证书，生产证书单独管理。
- **镜像核对**通过 13 项部署契约测试。模拟单个镜像错用旧地址时，预检在拉取前失败。用工作流的命名空间计算脚本、实际 Docker Compose 和生产脚本的 `--preflight-only` 离线核对了个人、组织和旧配置缺省值。另验 shell 覆盖为错误前缀会被拦截。仅使用临时示例配置，未验证远端权限、实际包、组织 CI 或生产环境。

## 迁移前保全

- [ ] 先核对未提交文件、分支和标签。保全本地工作，再按授权同步开发分支或保留可恢复的离线副本。逐一记下源仓关键引用与提交，迁移后比对。只存在于工作区或本地 Git 的内容不会随 GitHub 转移。
- [ ] 核对源仓管理权限、目标组织建仓权限、同名仓和 fork 网络冲突、可见性与团队权限。使用 GitHub [原仓转移](https://docs.github.com/en/repositories/creating-and-managing-repositories/transferring-a-repository)，保留历史、Issue、PR 与发布记录。不要预建占用目标名的空仓，也不要在旧地址重建仓库破坏重定向。
- [ ] 盘点 `master` 保护、Actions 策略、环境、密钥名称、部署密钥、Webhook 与团队访问范围。转移会保留关联配置，先确认接收方权限与凭据用途，勿把凭据值写进清单。
- [ ] 记录旧版五个镜像的完整路径、固定标签、摘要、可见性与可拉取身份。按 [GitHub Packages 权限说明](https://docs.github.com/en/packages/learn-github-packages/about-permissions-for-github-packages#about-repository-transfers)，GHCR 包仍归原账号，关联和继承权限需要复核。旧镜像无法取回时先处理恢复来源。

## 组织内验证

| 顺序 | 操作与通过条件 | 未通过时 |
| --- | --- | --- |
| 1. 接管核对 | 核对新仓归属、可见性、分支与标签提交、Release、Issue、PR、成员权限。确认后更新本地 `origin` 和 `.github/ISSUE_TEMPLATE/` 的安全策略与行为准则链接，验证私下报告入口。 | 保留旧引用清单和本地副本，先解决缺失或权限异常。 |
| 2. PR 与 CI | 按[分支治理](../adr/0001-branch-and-pr-governance.md)核对 `master` 保护与合并方式。比较完整候选，完成[验证基线](../guide/validation-baseline.md)及命中专题。用 `dev → master` PR 验证组织的 `Repo Quality`，检查下列六项结果和必需的 `Candidate Quality`。 | 普通 `dev` 推送不触发整套 CI。检查 Actions 策略、运行器和检查名称，保留门禁。 |
| 3. 集成 | 获准合并后，先将最新 `origin/master` 回灌 `dev` 并核对提交。 | 分支未对齐时暂停交付，保留共享历史。 |
| 4. 测试发布 | 另行授权后，用与目标提交版本一致的未占用 `v*-test` 验证 `Docker Images`、扫描策略、组织 GHCR 写入及拉取、五镜像摘要与 GitHub Pre-release。确认 Latest 仍指向正式版。 | 检查 `packages: write`、发布任务的 `contents: write`、包关联与可见性。缺任何镜像或发布页均保留未完成状态。 |
| 5. 组织首个正式版 | 有明确发布需要时，按[版本规则](../guide/version-governance.md)完成 Release Go。正式记录须先随候选进入目标提交，必要时另走 PR 与回灌。正式标签重新验证五镜像、固定版本和 Latest。 | 保留测试预发布与历史版本，禁止挪用标签或改写预发布。 |

核对 `.github/rulesets/master-protection.json` 与组织实际设置。六项检查为 Repo Hygiene、Frontend Lint、Baseline Quick、Backend Guard、Identity Guard 和 Native Images。按候选实际差异核对条件检查。通用检查不覆盖 Flutter 全平台，相关提交仍需对应验收证据。

现有正式发布为 `v26.8.1-release`。本地 `v26.8.2-test` 已指向 `3d87eb37`，源码版本 `26.8.2` 不能证明该标签包含当前修复。选新标签前先核对远端占用和版本契约，本轮不预定新版本号。

## 镜像切换与长期实例

发布工作流按仓库所有者的小写名称生成镜像前缀。GitHub 仓库转移和部署机改用新镜像是两次独立操作。

- 旧发布保留 `ghcr.io/laugh0608`。新组织对应 `ghcr.io/radishintelligence`。先核对目标轨道的 DbMigrate、Frontend、API、Auth、Gateway 五个镜像，再显式设置 `RADISH_IMAGE_REGISTRY` 和同一批 `RADISH_IMAGE_TAG`。保留现有自定义镜像源。
- 测试发布只用于隔离验证。生产须匹配正式发布记录。用 `docker compose --env-file deploy/.env -f deploy/docker-compose.yaml config --images` 在仓库根目录核对展开结果。预检无法证明镜像可拉取，需另验实际访问与摘要。
- 有服务器后，按[部署路径](../deployment/guide.md#deployment-paths)区分首次空环境与已有数据库。复核域名、HTTPS、持久卷、证书、备份与恢复。升级前单独留存旧镜像来源、版本、摘要和对应配置，迁移失败按[恢复边界](../guide/production-database-migration-deployment.md)处理。
- 长期实例就绪后，按实际反馈评估阅读、参与、通知回访与治理。官方服务与 Android 默认入口仍需[独立验收](current.md#条件满足后再启动)。主动生产使用数据采集继续冻结。
