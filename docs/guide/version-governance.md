---
maintenance: normative
---

# 产品版本与发布标识治理

> 本页是 Radish 产品版本、客户端版本、Git tag、镜像 tag 与发布记录的一致性真相源；若旧的架构总规范或部署总指南中的历史版本示例与本页冲突，以本页为准。

## 核心结论

- 根目录 `version.json` 是唯一允许人工决定产品版本的位置。
- .NET、npm workspaces、Rust 扩展与 Flutter 跟随同一个 Radish 日历版本。
- Flutter 的商店构建号独立递增，展示版本跟随产品版本。本轮未发布商店包，保留构建号 `1`。
- Git tag 的环境后缀只表示发布轨道，不改变产品版本。
- `v*-test` 在五镜像成功后自动创建 GitHub Pre-release，`v*-release` 自动创建正式 Latest Release；`v*-dev` 不创建 Release 页面。
- `Version Contract` 会阻止源码、lockfile、tag、镜像和正式发布记录不一致。
- 源码版本、既有标签与实际发行分别核对，见[当前进行中](../planning/current.md#最近结论)。历史正式标签和镜像可能早于 GitHub Release 页面自动化，迁移时的实测结果见[组织迁移与交付清单](../planning/organization-transfer.md)。

## 单一真值

`version.json` 当前包含：

```json
{
  "schemaVersion": 1,
  "productVersion": "27.1.1",
  "flutterBuildNumber": 1
}
```

- `productVersion`：Radish 产品日历版本，格式固定为 `YY.M.RELEASE`。
- `flutterBuildNumber`：Flutter Android `versionCode` / iOS `CFBundleVersion` 使用的正整数构建号。
- 发布轨道、Git tag 和镜像 tag 不写入该文件，由 tag 后缀表达。

禁止把任一生成字段当成新的版本来源。修改版本时先改 `version.json`，再执行：

```bash
npm run version:sync
npm run check:version-contract
```

同步结果必须与 `version.json` 一并提交。

## 跟随范围

| 资产 | 版本字段 | 规则 |
|------|----------|------|
| .NET 全部项目 | `Directory.Build.props` 的 `Version / AssemblyVersion / FileVersion` | 跟随 `productVersion` |
| npm 根项目与四个 workspace | 各 `package.json` 和根 `package-lock.json` | 跟随 `productVersion` |
| Rust 原生扩展 | `lib/radish.lib/Cargo.toml` 和同目录 `Cargo.lock` 的本地 `radish-lib` | 跟随 `productVersion`，不更新第三方依赖 |
| Flutter | `clients/radish.flutter/pubspec.yaml` | `${productVersion}+${flutterBuildNumber}` |
| 正式 Web 发布矩阵镜像 | DbMigrate、API、Auth、Gateway、Frontend | 使用同一个完整 Git tag |

Flutter 跟随产品版本，平台构建、签名与分发分别验收。Tauri 已弃用，不在当前版本同步脚本的检查范围内。

npm workspace 只允许根 `package-lock.json`。`frontend/radish.client` 与 `frontend/radish.console` 下不得恢复独立 lockfile。

## Tag 规则

基础格式：

```text
vYY.M.RELEASE-(dev|test|release)
```

需要区分同日多次候选或热更新时，可以使用：

```text
vYY.M.RELEASE.DDXX-(dev|test|release)
```

- `DD` 为 `01-31`。
- `XX` 为 `01-99`。
- `DDXX` 只扩展 tag 和镜像标识；源码产品版本仍为三段式 `YY.M.RELEASE`。
- 不带 `v`、月份补零、未知轨道或产品版本不匹配的 tag 会被拒绝。

示例：

- `v26.7.1-test`
- `v26.7.1.1203-test`
- `v26.7.1-release`
- `v26.7.1.1204-release`

本地创建 tag 前，用拟发布的完整标签设置 `RADISH_RELEASE_TAG`，再执行以下检查。

```bash
node scripts/version-contract.mjs --tag "${RADISH_RELEASE_TAG:?请先设置拟发布的完整标签}"
```

## 正式发布记录契约

`-release` tag 对应的提交必须已包含一份发布记录。记录文件顶部必须提供以下 front matter：

```yaml
---
releaseTag: v26.7.1-release
productVersion: 26.7.1
imageTag: v26.7.1-release
---
```

规则：

- `releaseTag` 必须等于即将创建的正式 Git tag。
- `productVersion` 必须等于 `version.json.productVersion`。
- `imageTag` 必须等于 `releaseTag`，五个正式镜像不得分别漂移。
- 同一个 `releaseTag` 必须且只能匹配一份发布记录。
- `dev / test` tag 不强制正式发布记录，但仍校验源码版本和 tag 格式。
- `test` Release 必须保持 `prerelease=true / latest=false`；正式 Release 必须保持 `prerelease=false` 并显式标记 Latest。
- GitHub Release 只复用已经存在的远端 tag；自动化必须使用 `--verify-tag`，不得在 Release job 内隐式创建或移动 tag。
- 自动生成 notes 时，`test` 与正式 Release 都以上一个可达的 `v*-release` tag 为起点，避免正式版紧跟测试版时只剩 `test -> release` 的窄差异。
- 同一 tag 的 workflow 重跑只能验证既有 Release 的 draft / prerelease 轨道；状态不一致必须失败，不自动覆盖 Release 或附件。

发布记录应在候选提交中先写明“尚未部署”的真实状态；部署后再补实际结果，不能在 tag 前预写成功结论。

## 自动门禁

- `npm run check:version-contract`：只读检查所有生成版本字段和 lockfile 归属。
- `npm run check:version-contract:self-test` 验证 tag 格式、发布记录元数据和 Rust 本地包锁定版本。缺少本地包或匹配到多个候选时停止同步。
- `npm run validate:baseline:quick`：包含以上两项。
- GitHub `Repo Quality` 通过 `Baseline Quick` 执行版本检查，结果汇入 PR 的 `Candidate Quality`。
- GitHub `Docker Images`：在登录 GHCR 和构建前执行 tag 校验；正式 tag 额外校验发布记录。Candidate Quality、五镜像漏洞策略和推送全部成功后，`test` tag 创建 Pre-release，正式 tag 创建 Latest Release。
- Docker 镜像统一写入 `org.opencontainers.image.version=<完整 tag>`。

## 发布顺序

1. 在 `dev` 确认目标产品版本并修改 `version.json`。
2. 执行 `npm run version:sync`，提交全部生成字段。
3. 完成 Release Go 验证，并把正式发布记录随候选提交纳入 `dev -> master` PR。
4. 合并到 `master` 后，先把最新 `origin/master` 回灌并推送到 `dev`，关闭本次 PR 的分支拓扑。
5. 在 tag 目标提交核对本地和远端均未占用拟用标识，设置 `RADISH_RELEASE_TAG` 并执行上面的版本检查。
6. 创建并推送 tag；Docker workflow 复核相同契约后才允许推送镜像。
7. 等待五镜像与漏洞策略全部成功，再确认同 tag GitHub Release 已自动创建：`test` 为 Pre-release 且不占用 Latest，正式轨道为 Latest Release。
8. 部署时设置 `RADISH_IMAGE_REGISTRY` 和 `RADISH_IMAGE_TAG`，核对五个镜像的来源与固定版本。
9. 部署后更新发布记录中的真实验证与回滚结论。

合并 `master`、创建 tag 和部署仍是三个独立决策。版本同步完成不自动授权创建 tag 或部署。

## 历史边界

- 不重写、不删除既有 Git tag 或已经发布的镜像。
- 不把测试 Pre-release 改写为正式 Release；从测试晋级正式轨道时创建新的 `v*-release` tag 和独立 Release。
- 历史 `26.1.1` 源版本与 `v26.3.x / v26.5.x` tag 的漂移作为既有事实保留。
- 新门禁只约束当前及未来提交，防止继续产生无法解释的版本组合。
