---
maintenance: living
status: done
---

# 组织迁移与交付清单

**2027-01-01 完成组织迁移与首版交付。** `laugh0608/Radish` 已[转移](https://docs.github.com/en/repositories/creating-and-managing-repositories/transferring-a-repository)至 [RadishIntelligence/Radish](https://github.com/RadishIntelligence/Radish)。[v27.1.1-release](https://github.com/RadishIntelligence/Radish/releases/tag/v27.1.1-release) 正式发布后转入[长期维护与观察](current.md)。长期实例的部署与验收另行安排。

## 接管复核

下表记录转移前后、组织首次发版前的快照。

| 项目 | 迁移前后比对结果 |
| --- | --- |
| 仓库 | GitHub ID 仍为 `1065255641`，公开，默认分支 `master`，未归档。旧仓网页、API 与 Git 地址均指向新仓。不要在旧地址重建同名仓库。 |
| Git | `dev@67ad64ea` 与 `master@d83c8ffb` 保持原提交，前者领先 40 个提交。逐项比对 17 个标签对象及其中 11 个附注标签的目标提交，全部一致。 |
| 协作 | 3 个 Issue、76 个 PR，均已关闭或合并。原管理员保留管理权，组织基础权限为读取。私下报告已启用，[安全策略](https://github.com/RadishIntelligence/Radish/security/policy)和[行为准则](https://github.com/RadishIntelligence/Radish/blob/master/CODE_OF_CONDUCT.md)可访问。 |
| 发布 | [Releases](https://github.com/RadishIntelligence/Radish/releases) 仅有 `v26.8.2-test` 预发布，指向 `3d87eb37`。正式标签 `v26.8.1-release` 指向 `e518a306`，五镜像仍可查。两次盘点均无正式 Latest 页面。 |
| 自动化 | 4 个工作流仍启用。仓库级环境、Actions 变量和密钥、Dependabot 密钥、部署密钥与 Webhook 数量未变。迁移没有触发组织内候选检查。 |

本地 `origin` 已更新并核对拉取和推送地址。其他旧克隆先核对远端，以下命令适用于 `origin` 直接指向原仓的 HTTPS 克隆。保留个人 fork 和自定义推送地址。

```bash
git remote -v
git remote set-url origin https://github.com/RadishIntelligence/Radish.git
git remote get-url --all origin
git remote get-url --push --all origin
git ls-remote --symref origin HEAD 'refs/heads/*' 'refs/tags/*'
```

## 组织权限与分支保护

- `Protect master via PR` 仍生效，禁止删除和非快进更新，要求 PR、解决评审对话及严格的 `Candidate Quality`。允许 merge 和 rebase，禁用 squash。`dev` 仍未设置保护。
- **管理员 PR 绕过列表已清空。** 迁移前允许管理员仅经 PR 绕过，迁移后实际规则更严格。仓内 `.github/rulesets/master-protection.json` 保留原模板，提交信息正则也仅见于模板。按 Conventional Commits 提交，勿直接用模板覆盖线上规则。
- **Actions 默认令牌权限由写入变为读取。** `Docker Images` 已显式声明 `packages: write`，发布页任务声明 `contents: write`。本轮已验证五镜像推送及两条轨道的发布页创建。
- **组织包可见性**。迁移前的镜像仍归个人命名空间。首发前组织内未见五个同名包。新建的五个 GHCR 包初始均为私有。逐一确认来源仓库和复验标签后，临时启用组织的 `Package creation → Public`，仅公开这五个包，随即恢复关闭。权限继承和其他包保持原状。恢复后五包均可匿名拉取。

## 组织内验证

[PR #80](https://github.com/RadishIntelligence/Radish/pull/80) 完成首次集成。`v27.1.1-test` 的前端镜像被扫描拦截，[PR #81](https://github.com/RadishIntelligence/Radish/pull/81) 修复后合并并快进回灌。`v27.1.1.0101-test` 与 `v27.1.1-release` 均从 `d0a90dc7` 发布，分别验收 Pre-release 和 Latest。首试标签和四个后端镜像保留。工作流、回归范围和摘要见 [27.1.1 发布记录](../records/m15-release-record-v27.1.1-2027-01-01.md)。

后续交付按当次授权复用下表。普通 `dev` 推送不触发整套 PR 检查。

| 顺序 | 操作与通过条件 | 未通过时 |
| --- | --- | --- |
| 1. PR 与 CI | 按[分支治理](../adr/0001-branch-and-pr-governance.md)比较完整候选，执行[验证基线](../guide/validation-baseline.md)及命中专题。通过 `dev → master` PR 核对 `Repo Quality` 六项检查及汇总结果 `Candidate Quality`。 | 检查 Actions 策略、运行器和检查名称，保留门禁。 |
| 2. 集成 | 获准合并后先将最新 `origin/master` 回灌 `dev` 并核对提交。 | 分支未对齐时暂停交付，保留共享历史。 |
| 3. 测试发布 | 按[版本规则](../guide/version-governance.md)使用与目标提交一致的未占用 `v*-test`，验证扫描策略、组织 GHCR 写入与拉取、五镜像摘要和 GitHub Pre-release。预发布不得占用 Latest。 | 保留原标签，检查工作流权限、包关联和可见性。缺镜像或发布页时继续标记为待验。 |
| 4. 正式发布 | 有明确发行需求时完成 Release Go。正式记录须先随候选进入目标提交，必要时另走 PR 与回灌。正式标签重新验证五镜像、固定版本和 Latest。 | 保留测试预发布与历史版本，禁止挪用标签或改写预发布。 |

六项检查为 Repo Hygiene、Frontend Lint、Baseline Quick、Backend Guard、Identity Guard 和 Native Images。迁移时的完整差异涉及目录调整与认证修复，命中后端与身份专题。通用检查不覆盖 Flutter 全平台，相关提交仍需对应验收证据。迁移时源码版本 `26.8.2` 与旧测试标签同号，组织首版使用独立版本。

迁移前资产提醒已复核。按历史 Git 对象去重，65 份二进制内容共 22,464,369 字节，64 份在原 `master` 已存在，含移动目录的 Noto 字体。新增 4,203 字节为 `3bf6df8f` 轮换的本地开发证书，生产证书单独管理。

## 镜像切换与长期实例

[GitHub Packages 权限说明](https://docs.github.com/en/packages/learn-github-packages/about-permissions-for-github-packages#about-repository-transfers)区分仓库和 GHCR 包的归属。工作流按新所有者生成 `ghcr.io/radishintelligence`，旧发布和部署缺省值继续使用 `ghcr.io/laugh0608`。

- **已复核旧镜像清单。** 对 DbMigrate、Frontend、API、Auth、Gateway 分别匿名读取 `v26.8.1-release`、`v26.8.2-test`、`v26.7.1.1204-release`、`latest`、`release-latest` 和 `test-latest`。30 份索引摘要与迁移前一致，60 次 Linux amd64 / arm64 子清单 HEAD 校验通过。未下载镜像层。组织前缀下的旧正式版未通过匿名访问验证。
- **离线部署预检**已覆盖个人、组织及旧配置缺省值。13 项部署契约测试覆盖单个镜像错用旧地址和配置不一致时的拦截。实际切换前核验同一轨道五镜像的访问和摘要，再设置 `RADISH_IMAGE_REGISTRY` 与同批 `RADISH_IMAGE_TAG`。保留自定义镜像源。
- 测试发布只用于隔离验证。生产须匹配正式发布记录。用 `docker compose --env-file deploy/.env -f deploy/docker-compose.yaml config --images` 在仓库根目录核对展开结果，另验实际拉取。
- 有服务器后，按[部署路径](../deployment/guide.md#deployment-paths)区分首次空环境与已有数据库。复核域名、HTTPS、持久卷、证书、备份与恢复。升级前单独留存旧镜像来源、版本、摘要和对应配置，迁移失败按[恢复边界](../guide/production-database-migration-deployment.md)处理。
- 长期实例就绪后，按实际反馈评估阅读、参与、通知回访与治理。官方服务与 Android 默认入口仍需[独立验收](current.md#条件满足后再启动)。主动生产使用数据采集继续冻结。
