---
maintenance: living
---

# 部署与容器指南

## 目标
本指南面向需要在本地或服务器上快速部署 Radish 的维护者，说明如何使用 DbMigrate、API、Auth、Gateway 与 Frontend 五个镜像入口，并通过 `deploy/docker-compose.local.yaml` 或 `deploy/docker-compose.yaml` 组织应用服务及 PostgreSQL / Redis。当前部署口径已经收束为“开发环境直接 IDE / 宿主机运行，本地容器验证保留容器内 HTTPS，测试与生产环境统一采用外部反代 HTTPS、容器内 HTTP，并默认启用 PostgreSQL / Redis”。

**部署组织首版时须显式指定镜像来源。** [v27.1.1-release 的五个镜像](../records/m15-release-record-v27.1.1-2027-01-01.md#image-digests)已通过双架构匿名拉取与摘要校验。仓库的 `deploy/.env.example` 默认使用旧个人镜像源和测试轨道。本版尚未部署长期实例。

在目标环境的 `deploy/.env` 中设置以下三项，再按下文核对其他生产配置。

```dotenv
RADISH_IMAGE_REGISTRY=ghcr.io/radishintelligence
RADISH_IMAGE_TRACK=release
RADISH_IMAGE_TAG=v27.1.1-release
```

发布、部署、复核与回滚可查阅以下资料。

- [M15 最小交付与部署基线](/guide/m15-delivery-baseline)
- [生产数据库迁移与发布编排](/guide/production-database-migration-deployment)
- [历史生产部署记录（v26.7.1.1204-release，2026-07-12）](../records/m15-release-record-v26.7.1.1204-2026-07-12.md)
- [M15 发布记录（v26.3.2-release，2026-04-06）](/records/m15-release-record-2026-04-06)
- [M14 宿主运行与最小可观测性基线（重定义）](/guide/m14-host-runtime-observability-baseline)
- [M14 宿主运行首轮执行清单](/records/m14-host-runtime-checklist)

其中本页继续保留环境口径、Compose 细节与部署注意事项；最小发布顺序、最小复核顺序与最小回滚基线统一收口到 `M15` 单一入口。

## 环境口径

当前仓库把部署与运行形态收束为四类：

- **开发运行**
  - 默认直接使用 IDE、`dotnet run` 与前端开发服务器
  - 继续使用仓库内置开发证书与 `localhost` 回调地址
  - 目标是调试效率，不要求与线上部署形态完全一致
- **本地容器验证**
  - 仅用于可选的本地容器构建与启动验证
  - 使用 `deploy/docker-compose.local.yaml`
  - 允许在本机执行 `build`，但不作为日常开发启动方式
- **测试部署**
  - 面向企业内部环境或外部客户试用
  - 直接拉取 `GHCR` 中已构建好的镜像，不在部署机现场构建
  - 与生产部署保持同构：外部 `Nginx / Traefik / Caddy` 终止 TLS，容器内部 `Gateway / Api / Auth` 只提供 `HTTP`
  - 默认启用 PostgreSQL / Redis，测试与生产的主要差异应收敛为镜像 tag、域名、证书路径、密钥和数据
  - `Auth` OIDC 签名 / 加密证书可在首次启动时自动生成并持久化；后续必须复用同一组证书
- **生产部署**
  - 面向正式外部客户
  - 所有生产环境必须固定与发布记录匹配的 `v*-release` 镜像，按[数据库是否已有数据](#deployment-paths)选择入口
  - 直接拉取 `GHCR` 中已构建好的发布镜像，不在部署机现场构建
  - 外部 `Nginx / Traefik / Caddy` 终止 TLS 并提供 `HTTPS`
  - 容器内部 `Gateway / Api / Auth` 只提供 `HTTP`
  - 默认启用 PostgreSQL / Redis
  - `Auth` OIDC 证书可在首次启动时自动生成并写入挂载目录；后续必须复用同一组证书

## 更换域名时的处理边界

### 不再需要手工修改的数据库数据

采用 `AttachmentId / attachment://` 的新写入与已迁移数据已经完成“去 URL 真值化”收口。更换域名时，不再需要手工修改以下字段：

- `Attachment` 记录
- `Sticker.AttachmentId`、`StickerGroup.CoverAttachmentId`
- `Reaction.StickerAttachmentId`
- `ChannelMessage.AttachmentId`
- `Product.IconAttachmentId`、`Product.CoverAttachmentId`
- `ProductCategory.IconAttachmentId`
- `Order.ProductIconAttachmentId`
- 正文中的 `attachment://{id}` 引用

例外：历史 Markdown / 富文本、Wiki revision、`Site.Branding.FaviconUrl` 或外部缓存若仍保存 `/uploads/**` 或旧域名绝对 URL，必须在关闭兼容静态入口或切换域名前完成盘点、迁移与抽样验证。

原因很简单：

- 附件实体当前只存 `StoragePath` / `ThumbnailPath` 等存储信息；
- 业务实体统一存 `AttachmentId`；
- `voUrl` / `voThumbnailUrl` 等展示字段全部在运行时派生。

### 更换域名时真正需要调整的内容

- `RADISH_PUBLIC_URL`
- 外部反向代理的域名、证书与回源配置
- OIDC `Issuer`、客户端回调地址和登录登出入口
- 前端运行时公开入口配置
- 如果外部系统缓存了旧域名下的临时访问链接 `accessUrl`，需要重新分发新链接

### 资源访问路径要求

- 业务侧统一推荐通过 `/_assets/attachments/{id}` 与 `/_assets/attachments/{id}/thumbnail` 暴露媒体资源。
- `Radish.Gateway` 当前已内建 `/_assets/attachments/** -> Radish.Api` 转发。
- 如果系统通过外层反代统一对外，仍需确保该路径被放行到 Gateway，而不是被静态站点或默认首页兜底吞掉。
- 用户上传根目录不得通过 `/uploads/**` 直接暴露；当前只保留 `/uploads/DefaultIco/**` 版本内置可信图标。业务附件必须经过 `/_assets/attachments/**` 的状态与访问权限判定。

## 仓库发版与合并流程

`master` 只通过 Pull Request 合并，禁止直接 push、force push 与删除；日常开发和必要验证在 `dev` 或功能分支完成。PR 合并后必须先把最新 `origin/master` 回灌到 `dev`，再开始下一轮开发。

正式发布还必须满足：

- 按 [M15 交付与部署基线](/guide/m15-delivery-baseline)完成本地与 CI 门禁。
- 按[产品版本与发布标识治理](/guide/version-governance)校验机器可读发布记录、候选提交和 tag。
- 等待 `Docker Images` 为 DbMigrate、Api、Auth、Gateway、Frontend 产出同一固定 tag 的镜像。
- 生产部署只消费该固定 tag，不以 `release-latest` 或 `latest` 作为可追溯版本。

发布记录入口见[记录与验收索引](../records/index.md)。

## 先决条件
- Docker Engine ≥ 24，能够拉取 `mcr.microsoft.com/dotnet/*` 官方镜像。
- 若 `GHCR` 包为私有，还需要准备 `docker login ghcr.io` 所需凭据。
- .NET SDK 10.0.0+，用于调试或本地 `dotnet publish`。
- Node.js 24+：可选，用于宿主机本地构建前端；`frontend/Dockerfile` 当前直接基于 Node 24 多阶段镜像完成构建与运行时封装。
- PostgreSQL / Redis：测试与生产 Compose 默认会启动 PostgreSQL 16 与 Redis 7，并通过环境变量覆盖 `Databases` 与 `Redis` 共享配置；本地容器验证仍可继续使用 SQLite + 内存缓存。
- **Auth 证书**：准备好 OIDC 签名/加密证书（`.pfx` 文件），或至少预留一个可持久化写入的挂载目录供容器在首次启动时自动生成证书；默认的 `certs/dev-auth-cert.pfx` 仅用于本地联调，生产必须替换。

## 当前仓库资产

- 后端镜像：
  - `src/Radish.DbMigrate/Dockerfile`
  - `src/Radish.Api/Dockerfile`
  - `src/Radish.Auth/Dockerfile`
  - `src/Radish.Gateway/Dockerfile`
- 前端镜像：
  - `frontend/Dockerfile`
  - `frontend/scripts/serve-static.mjs`
- 最小编排：
  - `deploy/docker-compose.yaml`
  - `deploy/docker-compose.local.yaml`
- 生产交付样例：
  - `deploy/.env.example`
  - `deploy/nginx.prod.conf`
- CI / 镜像工作流：
  - `.github/workflows/repo-quality.yml`
  - `.github/workflows/docker-images.yml`
- 容器证书入口脚本：
  - `scripts/docker/auth-entrypoint.sh`
  - `scripts/docker/gateway-entrypoint.sh`
  - `scripts/docker/cert-utils.sh`

## GHCR 镜像工作流

当前仓库已补 `Docker Images` 工作流，默认采用 `GHCR` 作为统一镜像仓库，口径如下：

- `Repo Quality`：仅在 `pull_request -> master / dev` 与 `workflow_dispatch` 触发，不再因普通 `dev` push 消耗资源
- `push -> v*-dev`：构建五个镜像入口，并把 `radish-dbmigrate`、`radish-api`、`radish-auth`、`radish-gateway`、`radish-frontend` 以 `<tag>` + `dev-latest` 推送到 `GHCR`
- `push -> v*-test`：构建五个镜像入口，并把 `radish-dbmigrate`、`radish-api`、`radish-auth`、`radish-gateway`、`radish-frontend` 以 `<tag>` + `test-latest` 推送到 `GHCR`
- `push -> v*-release`：构建五个镜像入口，并把 `radish-dbmigrate`、`radish-api`、`radish-auth`、`radish-gateway`、`radish-frontend` 以 `<tag>` + `release-latest` + `latest` 推送到 `GHCR`
- `workflow_dispatch`：可手动补跑；仅当当前 ref 为 `v*-dev`、`v*-test` 或 `v*-release` tag，且显式启用 `push_backend`、`push_frontend` 对应开关时，才会推送对应镜像

工作流按仓库所有者的小写名称生成 `ghcr.io/<owner>`。组织首版及后续组织构建使用 `ghcr.io/radishintelligence`，迁移前的版本仍从 `ghcr.io/laugh0608` 获取。部署机按实际发行来源设置 `RADISH_IMAGE_REGISTRY`。切换条件见[组织迁移与交付清单](../planning/organization-transfer.md#镜像切换与长期实例)。

- `ghcr.io/<owner>/radish-dbmigrate`
- `ghcr.io/<owner>/radish-api`
- `ghcr.io/<owner>/radish-auth`
- `ghcr.io/<owner>/radish-gateway`
- `ghcr.io/<owner>/radish-frontend`

2026-07-12 的生产部署与 PostgreSQL / OpenIddict 前滚记录仅适用于 `v26.7.1.1204-release`。新版本须在目标实例单独验证。

当前 tag 规则如下：

- `v*-dev`：`<tag>`、`dev-latest`
- `v*-test`：`<tag>`、`test-latest`
- `v*-release`：`<tag>`、`release-latest`、`latest`

测试可使用 `test-latest` 或固定 `v*-test`。生产必须设置 `RADISH_IMAGE_TRACK=release` 和与发布记录一致的 `RADISH_IMAGE_TAG`（完整的 `v*-release` tag），禁止用浮动别名。

当前 `frontend` 已接入统一 GHCR 推送规则；之所以可以直接纳入，是因为：

- `frontend/scripts/serve-static.mjs` 已支持按请求返回 `/runtime-config.js` 运行时配置脚本
- `radish.client` 与 `radish.console` 当前都会优先读取运行时注入的公开地址与功能开关，再回退到构建期 `VITE_*`
- `deploy/docker-compose.local.yaml` 与部署态 `deploy/docker-compose.yaml` 也已为 `frontend` 容器补齐运行时环境变量入口

同一前端镜像可通过运行时配置复用。首次使用新命名空间时，需按目标身份重新核对五个镜像的可拉取性和摘要。

当前统一日志 collector 仍处于隔离验证阶段，尚未加入生产 Compose；`RadishLogging.Enabled` 默认关闭。`deploy/logging` 脚本和 Frontend 镜像中的生成适配不表示部署已切换为集中入库，进度与门禁见[统一日志契约](/features/unified-logging-contract)。

## 构建服务镜像
以下内容主要用于 `CI`、本地容器验证或手动验证镜像入口。测试部署与生产部署默认应直接拉取 `GHCR` 里的预构建镜像，而不是在部署机执行 `docker build` 或 `docker compose build`。

当前仓库已提供首版最小镜像链，对应五个构建入口：

- `src/Radish.DbMigrate/Dockerfile`：发布数据库初始化入口，默认用于容器部署时的 `apply` 一次性任务，处理业务库结构、OpenIddict 迁移、基础数据和严格检查。
- `src/Radish.Api/Dockerfile`：发布 API，并把仓库 `docs/` 一并带入镜像，确保固定文档能力在容器内可用。
- `src/Radish.Auth/Dockerfile`：发布 OIDC 服务，并把仓库 `certs/` 带入镜像，便于本地 / 内部开发版使用默认开发证书。
- `src/Radish.Gateway/Dockerfile`：发布网关服务，作为默认对外入口。
- `frontend/Dockerfile` 使用 `node:24-bookworm-slim` 构建 client / console，最终运行层为 `node:24-alpine3.25`。构建时需访问 Alpine 官方软件源，将 `busybox`、`busybox-binsh` 和 `ssl_client` 的版本下限设为 `1.38.0-r12`。切换 Alpine 分支时重新核对修复版本。
  运行层保留静态产物、内置静态服务器及统一日志适配与策略，移除 npm / npx / Corepack / Yarn 入口，统一托管 `/` 与 `/console/`。

常用单镜像构建命令如下：

```bash
docker build \
  -f src/Radish.DbMigrate/Dockerfile \
  --build-arg BUILD_CONFIGURATION=Release \
  -t radish/dbmigrate:local .

docker build \
  -f src/Radish.Api/Dockerfile \
  --build-arg BUILD_CONFIGURATION=Release \
  -t radish/api:local .

docker build \
  -f src/Radish.Auth/Dockerfile \
  --build-arg BUILD_CONFIGURATION=Release \
  -t radish/auth:local .

docker build \
  -f src/Radish.Gateway/Dockerfile \
  --build-arg BUILD_CONFIGURATION=Release \
  -t radish/gateway:local .

docker build \
  -f frontend/Dockerfile \
  -t radish/frontend:local .
```

当前前端镜像不再依赖构建期 `VITE_*` 参数；运行时会通过容器环境变量按请求返回配置脚本：

- 静态服务会在请求 `/runtime-config.js` 时动态返回运行时配置
- 运行时默认优先读取 `RADISH_PUBLIC_URL`
- 部署态默认只注入 `RADISH_PUBLIC_URL`，前端运行时配置统一回退到同一个 Gateway 公开入口
- 静态服务会拒绝 `//`、非法路径编码和 absolute-form 等异常请求目标并返回 `400`；拒绝日志只记录截断、转义且移除查询参数后的路径，单个异常请求不得结束 Node 进程

> 说明：当前 `frontend` 镜像已纳入统一 GHCR 推送链路，并完全切到运行时配置注入。最终层不承担依赖安装或现场构建职责；基础镜像、系统包或 Node 运行层发生变化时，必须重新执行最终镜像 High / Critical 扫描，不能只依据构建层审计结果。

## 运行容器
当前最小链默认以 `Gateway` 作为唯一对外入口。Compose 现在收束为两类：

- `deploy/docker-compose.yaml`：测试 / 生产共用的部署态编排，直接拉取远程镜像，默认启用 PostgreSQL / Redis，`Gateway` 容器内监听 HTTP，外部反代终止 HTTPS。
- `deploy/docker-compose.local.yaml`：本地容器验证编排，保留本地 `build` 入口，默认使用 SQLite + 内存缓存，并让 `Gateway` 在容器内监听 HTTPS。

开发运行不走 Compose；Compose 只建议按以下两种组合使用：

- 本地容器验证：`deploy/docker-compose.local.yaml`
- 测试 / 生产部署：进入 `deploy/` 目录后使用默认 `docker-compose.yaml + .env`

### 开发运行：IDE / 宿主机直跑

新库先按[快速开始](../guide/getting-started.md#local-database-init)初始化。已就绪的库可直接使用 IDE、`dotnet run`、`npm run dev` 或启动脚本。

### 本地容器验证

```bash
docker compose -f deploy/docker-compose.local.yaml build
docker compose -f deploy/docker-compose.local.yaml up -d
```

本地容器验证口径如下：

- `dbmigrate`：先执行一次 `apply`，自动补齐共享业务库表结构与基础数据
- `RadishDeployment__Stage=local` 与 `Seed__DeveloperDefaultsEnabled=true`：允许创建 `system / admin / test` 开发演示账号、默认密码、默认头像与用户角色绑定，仅用于本地容器验证
- `gateway`：对外监听 `https://localhost:5000`
- `api`：容器内监听 `5100`
- `auth`：容器内监听 `5200`
- `frontend`：容器内监听 `80`，由 `Gateway` 反向代理 `/` 与 `/console/`

本地容器验证时，`Gateway` 镜像会内置 `certs/dev-gateway-cert.pfx` 作为开发证书，使 `https://localhost:5000` 可以直接完成 TLS 握手；若浏览器提示证书不受信任，请先在宿主机信任该开发证书。

<a id="deployment-paths"></a>

### 测试 / 生产部署

先确认目标环境和数据库状态。新机器挂载了旧数据或恢复了备份时，仍按已有库处理。

| 场景 | 镜像与执行入口 |
| --- | --- |
| 测试部署与更新 | `RADISH_IMAGE_TRACK=test`，可用 `test-latest` 或固定 `v*-test`。已有测试库先按[数据库变更要求](../guide/database-schema-change-governance.md)备份并确认可恢复，再使用下方 Compose 流程。 |
| 生产首次空环境 | 先满足下方全部生产配置要求，再使用 Compose。Api 和 Auth 等待一次性 `dbmigrate apply` 成功，`apply` 自带严格检查。 |
| 已有生产库升级 | 使用[生产发布脚本](../guide/production-database-migration-deployment.md)。脚本停写、备份六库、执行 `apply` 和独立 `verify`。迁移或校验失败后保持应用停止。 |

**准备配置**

仅在首次准备部署目录且不存在 `deploy/.env` 时，从仓库根目录执行以下两条命令。已有环境保留原文件和数据路径。

```bash
cp deploy/.env.example deploy/.env
chmod 600 deploy/.env
```

在 `deploy/.env` 中填入真实的外部 HTTPS 地址、PostgreSQL 与 Redis 凭据、持久化目录和 Auth 证书口令。生产首次部署与升级均须满足以下条件。

- `RADISH_IMAGE_REGISTRY` 按实际发布来源填写。组织首版使用 `ghcr.io/radishintelligence`。迁移前的发行及未指定前缀的配置沿用 `ghcr.io/laugh0608`。自建镜像源保留其实际前缀。
- 同时设置 `RADISH_IMAGE_TRACK=release` 与 `RADISH_IMAGE_TAG`。五个镜像固定为同一个不可变 `v*-release` tag，须与[发布记录](/guide/version-governance)匹配。模板中按轨道推导的浮动别名不能用于生产。
- 设置 `RADISH_DEPLOYMENT_STAGE=production` 与 `RADISH_SEED_DEVELOPER_DEFAULTS_ENABLED=false`，指定专用 `RADISH_BACKUP_PATH`。逐项核对[生产变量清单](/guide/production-database-migration-deployment)。

**测试环境与生产首次空环境**

空库首次启动前，将站点及初始化接口的访问限制在部署人员范围内。已有测试库先完成备份。从仓库根目录进入 `deploy/`，核对展开后的镜像与挂载路径。配置输出可能包含凭据，勿粘贴到日志或工单。

```bash
cd deploy
docker compose config --images
docker compose config
```

确认目标、备份和访问限制后，继续在 `deploy/` 执行。

```bash
docker compose pull
docker compose up -d
```

首次空库在未启用开发账号种子时，打开 `/` 会要求初始化首个管理员。由部署人员完成创建，重新加载并确认 `voRequiresAdminInitialization=false`，验证管理员能登录后再对普通用户开放。

**已有生产库升级**

回到仓库根目录运行 `./deploy/deploy-production.sh --preflight-only`。预检通过后，按[维护窗口与失败处理流程](/guide/production-database-migration-deployment)执行获批的正式发布。即使没有待执行的迁移，也必须保留独立校验。

部署态由环境变量把 Main、Log、Message、Chat、OpenIddict 与 Hangfire 指向 PostgreSQL，并启用 Redis；公开地址、Gateway、Issuer、CORS 与 OIDC 回调统一服从 `RADISH_PUBLIC_URL`。TLS 在外部反向代理终止，容器内保持 HTTP。持久化目录、证书生成和生产 migration 的完整契约分别见[配置管理](/guide/configuration)、[OpenIddict 数据库与迁移](/guide/authentication-openiddict-database)和[生产数据库迁移与发布编排](/guide/production-database-migration-deployment)。

### 持久化目录与整目录迁移

默认镜像部署的全部宿主持久化路径都在 `deploy/` 内，Compose 首次启动自动创建缺失目录：

```text
deploy/
├── .env
├── docker-compose.yaml
├── postgres-init/
├── data/
│   ├── postgres/       # 六个 PostgreSQL 数据库
│   ├── redis/          # Redis AOF
│   ├── auth-certs/     # OIDC 签名、加密证书
│   └── app/            # 附件、分片、配置及 API/Auth Data Protection 密钥
├── logs/               # 宿主日志
└── backups/            # 生产发布脚本的逻辑备份
```

路径调整不改变[首次空环境和已有生产库的部署流程](#deployment-paths)。

**旧部署迁入新布局**：先保留现有 `.env` 和镜像版本，再在原 Compose 配置下停止全部容器。以下复制示例仅适用于旧版默认路径；自定义路径以当前 `docker compose config` 的挂载源为准，不输出或共享含密码的解析配置。

```bash
# 当前位于 deploy；先停止旧路径下的全部容器，包括 PostgreSQL / Redis。
docker compose stop
# 新目标必须尚不存在，避免混合两份 PostgreSQL 数据目录。
test ! -e data && mkdir data
cp -a ../DeployData/Postgres data/postgres
cp -a ../DeployData/Redis data/redis
cp -a ../DeployData/AuthCerts data/auth-certs
cp -a ../DataBases data/app
# 若旧 Logs / DeployBackups 存在且新目标不存在，再分别复制：
# cp -a ../Logs logs
# cp -a ../DeployBackups backups
```

保留 `.env` 内原有密码、库名、项目名、域名、证书口令；只将路径改为 `.env.example` 中的 `./data/postgres`、`./data/redis`、`./data/auth-certs`、`./data/app`、`./logs` 和 `./backups`。切换代码时先核对最终挂载，再按对应部署流程启动。旧 `.env` 的显式路径不会被新默认值自动覆盖，未搬迁前可继续保持旧挂载；旧 `DataBases / Logs` 可通过新增的 `RADISH_APP_DATA_PATH / RADISH_LOGS_PATH` 显式指定。完成附件、登录和数据核对前保留原目录。

**整目录冷备份 / 搬机**：停止全部容器后，在父目录以可保留 UID/GID、权限与隐藏文件的方式打包整个 `deploy`，包括 `.env`；恢复到目标机器时保留文件属主和权限。使用相同 PostgreSQL 主版本及兼容架构，固定五个应用镜像的版本或 digest 后再启动。`test-latest` 是可变别名，单独保存 `.env` 并不能固定它指向的镜像。不要在 PostgreSQL 运行中直接压缩数据目录；在线备份应使用逻辑备份或数据库支持的一致性备份方案。

这一保证适用于默认本地存储和 `deploy` 内路径。自定义到目录外的挂载、符号链接指向的数据、S3/对象存储及外部 TLS 反向代理配置需另行备份；压缩包含凭据与私钥，应按部署密钥保管。开发专用 `docker-compose.local.yaml` 仍按本地源码与开发证书布局运行，不属于此独立镜像部署布局。

### 最小回滚入口

测试环境可按 [M15 最小交付与部署基线](/guide/m15-delivery-baseline) 切回已知可用 tag。生产环境必须先判断 migration 是否开始以及新旧 schema 是否兼容，不能默认只回退镜像；停止线、整批六库恢复和人工授权边界见[生产数据库迁移与发布编排](/guide/production-database-migration-deployment)。

**附件与分片部署边界**：

- `${FileStorage:Local:BasePath}`（默认 `DataBases/Uploads`）与 `ChunkedUpload:TempChunkPath`（默认 `DataBases/Temp/Chunks`）都必须位于持久化挂载内；Gateway 和外层反向代理只放行 `/_assets/attachments/**` 与可信 `DefaultIco` 路由，不映射整个 `/uploads/**`。
- 当前会话互斥使用进程内 `AsyncKeyedLock`，启用分片上传的 `Radish.Api` 必须保持单实例；扩容前需同时具备共享临时存储、按会话分布式锁和故障切换验收，粘性会话不能作为一致性保证。细节见[文件上传与附件管理](/features/file-upload-design)。
- 合并到 `master` 前至少盘点历史 `/uploads/**` 直链；阶段验收取得启动授权后，再通过真实 Gateway 验证用户上传静态路径不可达、`DefaultIco` 可达及受控附件状态 / 私有访问规则。

## Docker Compose 示例
本地容器验证可先用 `docker compose -f deploy/docker-compose.local.yaml config` 核对配置，再按上文执行本机构建和启动。测试与生产按[场景表](#deployment-paths)选择入口。

- 本地容器验证默认使用仓库共享配置中的 SQLite 与内存缓存；测试与生产默认启用 PostgreSQL / Redis。
- 本地容器验证、测试与生产首次空环境由 Compose 安排 `dbmigrate apply`。已有生产库升级由发布脚本编排备份、迁移、独立校验与应用重建。
- `DataBases/` 与 `Logs/` 会挂载到宿主机，便于保留本地 SQLite、上传文件与运行日志。
- `Frontend` 运行的是预构建镜像；该镜像在 `CI` 中统一构建，并同时托管 `radish.client` 与 `radish.console`。
- 部署态 `frontend / api / auth / gateway` 统一使用 `restart: unless-stopped`，用于进程异常退出后的自动恢复；一次性 `dbmigrate` 不配置重启策略，人工 `docker compose stop` 仍保持停止语义。
- `Gateway` 会通过环境变量把 `/` 与 `/console/` 反代到前端容器，并把 `/api`、`/connect`、`/Account` 等路径转发给对应后端服务。
- `GatewayRuntime__EnableHttpsRedirection` 当前已作为运行时开关显式暴露，可与 `ASPNETCORE_URLS` 一起切换容器内部的 HTTP / HTTPS 监听模式。
- 开发运行默认使用 IDE / 宿主机直跑，不走 Compose。
- 本地容器验证默认保持项目既有口径：`Gateway` 作为唯一对外 HTTPS 入口，访问地址为 `https://localhost:5000`。
- 测试部署与生产部署默认保持同构：外层 HTTPS、内层 HTTP、PostgreSQL、Redis、持久化 Auth OIDC 证书。
- 测试部署与生产部署默认直接拉取 `GHCR` 预构建镜像，不在部署机执行 `build`。
- 部署态 PostgreSQL 覆盖范围包含 SqlSugar 管辖的 `Main / Log / Message / Chat`、OpenIddict EF Core 存储与 Hangfire 存储；本地容器验证继续默认使用 SQLite provider。

## 数据库初始化与迁移（Radish.DbMigrate）

`Radish.DbMigrate` 是业务库与 OpenIddict schema 的唯一写入入口。`doctor` 和 `verify` 只读；`apply` 对空库执行初始化，对已有库按 ledger 顺序前滚 migration，并执行安全的幂等 seed 和严格校验。

本地或隔离测试环境：

```bash
dotnet run --project src/Radish.DbMigrate/Radish.DbMigrate.csproj -- doctor
dotnet run --project src/Radish.DbMigrate/Radish.DbMigrate.csproj -- apply
dotnet run --project src/Radish.DbMigrate/Radish.DbMigrate.csproj -- verify
```

本地需要单独检查结构初始化时可使用 `init`。生产禁止单独调用 `init / seed`，按[部署场景](#deployment-paths)执行。

新增表、字段、索引、约束与数据回填必须进入有序 migration；开发默认账号只允许在 `local/test` 且显式开启开发种子时创建。完整模型、ledger、双 provider 验证与恢复规则见[数据库结构变更协作口径](/guide/database-schema-change-governance)和[生产数据库迁移与发布编排](/guide/production-database-migration-deployment)。

## 反向代理配置

### 最佳实践：TLS 终止在反向代理层

生产环境推荐使用反向代理（Nginx/Traefik/Caddy）处理 HTTPS，后端服务监听 HTTP 端口。

#### 架构流程

```
用户浏览器 → HTTPS (443)
    ↓
Nginx/Traefik (TLS 终止)
    ↓
HTTP (5000/5100) → ASP.NET Core 应用
```

#### 优势

1. **TLS 终止发生在反向代理层** - 证书只需在 Nginx/Traefik 配置一次，简化证书管理和续期
2. **性能更好** - 避免双重 TLS 握手和加密/解密开销，内网通信不需要加密（可信网络）
3. **配置更简单** - 后端应用不需要配置证书，Kestrel 只监听 HTTP

#### 当前仓库交付文件

- `deploy/nginx.prod.conf`：当前仓库随代码交付的生产反向代理样例，默认采用“宿主机 Nginx 终止 HTTPS，再回源 `127.0.0.1:5000`”的口径。
- `deploy/.env.example`：当前部署态组合的最小变量样例，至少覆盖 `RADISH_IMAGE_TRACK`、`RADISH_PUBLIC_URL`、PostgreSQL / Redis 密码，以及 Auth 证书密码。用于生产时必须显式设置 `RADISH_IMAGE_TAG` 并完成[生产配置](#deployment-paths)。
- `src/Radish.Gateway/Program.cs`：当前已经显式启用 `X-Forwarded-For / X-Forwarded-Proto / X-Forwarded-Host` 识别，能够正确处理反代后的 Scheme、Host 与重定向。
- `Radish.Auth`：OpenIddict transport security 在非 Development 环境不允许关闭；Gateway 的 `/Account` 与 `/connect` 路由会显式传递 `X-Forwarded-Proto`，Auth 仅处理最近一跳。部署编排必须继续只对 Auth 使用 `expose: 5200`，不得添加宿主 `ports`。

#### Nginx 落地步骤

1. 复制 `deploy/nginx.prod.conf` 到服务器的 Nginx 主配置或站点配置位置。
2. 把 `server_name` 改成真实域名，把 `ssl_certificate` / `ssl_certificate_key` 改成正式证书路径。
3. 保持 `proxy_pass http://127.0.0.1:5000;`，即可覆盖 `/`、`/console/`、`/api`、`/connect`、`/Account`、`/health` 等当前 Gateway 入口。
4. 若 Nginx 不是宿主机部署，而是作为同一 Docker 网络内的单独容器运行，请把 upstream 从 `127.0.0.1:5000` 改为 `gateway:5000`。
5. 校验并重载 Nginx：

   ```bash
   nginx -t
   systemctl reload nginx
   ```

### 注意事项

- **本地容器验证**：`deploy/docker-compose.local.yaml` 当前直接让 Gateway 在容器内终止 TLS，并只对宿主机暴露 `https://localhost:5000`
- **测试 / 生产部署**：进入 `deploy/` 目录后，`docker compose` 会自动读取 `docker-compose.yaml` 与 `.env`，由 `.env` 注入真实域名、镜像 tag 与密钥，再由外层 Nginx 终止 HTTPS
- **生产环境**：Gateway / Api / Auth 当前仍默认走 HTTP 容器内通信，TLS 只在反向代理层终止
- **内网可信场景**：反代到 HTTP 端口是安全的
- **零信任架构**：如需端到端加密，可配置反代到 HTTPS，但需要额外证书管理

### OIDC 证书滚动更新流程

1. 按[证书管理与轮换核对](../guide/authentication.md#签名证书轮换核对)准备独立路径与回退材料，记录轮换日期和下次到期时间。
2. 核对 `RADISH_AUTH_CERTS_PATH` 的挂载与 `RADISH_AUTH_SIGNING_CERT_PASSWORD`、`RADISH_AUTH_ENCRYPTION_CERT_PASSWORD`。默认 Compose 将签名和加密证书分别放在 `/app/certs/auth-signing.pfx` 和 `/app/certs/auth-encryption.pfx`。Api 只读挂载同一目录，验签使用签名证书。
3. 按获批的轮换方案协调 Auth 与所有 Api 实例加载新配置。单独重启 Auth 无法确认 Api 已同步验签证书。涉及已有生产库升级时，仍走[生产发布编排](/guide/production-database-migration-deployment)。
4. 按[公开入口检查](../guide/authentication.md#oidc-gateway-check)核对 `issuer` 和实际 `jwks_uri`，确认公钥集中包含新签名证书的 `kid`。分别核对受保护 API 对新旧令牌的处理，切换与回退窗口结束后再按方案处理旧证书。

## 上线前交付复核清单

> 适用于：首版 `dev` 已达到“可发内部开发版”，且已具备真实外部 HTTPS 域名、Auth 证书，以及 Docker 镜像可构建 / 可推送 / 可部署条件，准备进一步做真实外部域名部署、对外可访问环境联调或上线前最后一轮交付复核。

### 目标

- 把“容器能启动”进一步提升为“真实外部访问口径可用”
- 确认公开域名、外层反代、Auth 证书、OIDC 回调地址与容器内配置完全一致
- 为后续 Git tag / Release / 对外环境部署留一份可复用的事实记录

### 进入条件

- `master` PR 的聚合检查 `Candidate Quality` 已通过，组件见[分支与 PR 治理 ADR](../adr/0001-branch-and-pr-governance.md)
- `npm run validate:baseline` 已通过
- 如本轮触达宿主 / 配置 / `DbMigrate` / 部署链，`npm run validate:baseline:host` 已通过
  - 当前它也是 `M14` 的默认宿主验证入口，失败时优先回到 [M14 宿主运行首轮执行清单](/records/m14-host-runtime-checklist) 按顺序分诊
- 当前没有阻塞主线的已知 `P0 / P1` 问题
- 已具备真实外部 HTTPS 域名，可为 `deploy/.env` 提供真实 `RADISH_PUBLIC_URL`
- 已具备可持久化 Auth OIDC 证书的宿主目录；首次部署可由容器自动生成，后续必须复用同一组证书
- 已具备 Docker 镜像可构建、可推送、可拉取、可部署的最小条件

### 建议执行顺序

1. **先确认生产变量与证书路径**
   - `RADISH_IMAGE_TRACK=release` 且 `RADISH_IMAGE_TAG` 为与发布记录匹配的不可变 `v*-release` tag
   - `RADISH_DEPLOYMENT_STAGE=production`、`RADISH_SEED_DEVELOPER_DEFAULTS_ENABLED=false`，已配置专用 `RADISH_BACKUP_PATH`
   - `deploy/.env` 中的 `RADISH_PUBLIC_URL` 必须与真实外部 HTTPS 域名完全一致
   - `RADISH_POSTGRES_USER / RADISH_POSTGRES_PASSWORD / RADISH_REDIS_PASSWORD`
   - `RADISH_AUTH_SIGNING_CERT_PASSWORD / RADISH_AUTH_ENCRYPTION_CERT_PASSWORD` 应分别用 `openssl rand -hex 32` 生成，并在 `RADISH_AUTH_CERTS_PATH` 目录生命周期内保持不变
   - 确认 `RADISH_POSTGRES_DATA_PATH / RADISH_REDIS_DATA_PATH / RADISH_AUTH_CERTS_PATH` 指向的宿主目录会被保留和备份

2. **先做静态展开，不直接启动**
   - 从仓库根目录进入 `deploy/` 后执行：
     ```bash
     cd deploy
     docker compose config
     ```
   - 确认 `dbmigrate / gateway / api / auth / frontend` 五个镜像均为指定版本
   - 确认 `RADISH_PUBLIC_URL`、镜像 tag、`GatewayRuntime__EnableHttpsRedirection=false` 等关键变量都已落到最终配置

3. **再校验外层反代**
   - Nginx / Traefik / Caddy 的公开域名需与 `RADISH_PUBLIC_URL` 保持一致
   - 外层反代必须保留：
     - `Host`
     - `X-Forwarded-For`
     - `X-Forwarded-Proto`
     - `X-Forwarded-Host`
   - 若使用 Nginx，可基于 `deploy/nginx.prod.conf` 修改 `server_name` 与证书路径后再上线

4. **按数据库状态发布并做运行态检查**
   - 首次空环境可按[部署场景](#deployment-paths)启动 Compose。
   - 已有生产库升级回到仓库根目录执行[预检与获批发布](/guide/production-database-migration-deployment)。
   - 启动后至少确认：
     - `/health` 可访问
     - 首次空库已完成首个管理员初始化，`/` 可进入纯 Web 默认入口 `/discover`
     - `/desktop` 可打开 WebOS 保留入口
     - `/console/` 可打开 Console
     - Auth / Gateway / Api 容器日志中没有证书加载失败、Issuer 不匹配或重定向异常
   - 若这里失败，不要直接扩大排查范围，优先回到 [M14 宿主运行首轮执行清单](/records/m14-host-runtime-checklist) 确认是 `doctor/verify`、宿主日志还是网关 / 反代链路的问题

5. **做真实外部域名链路验证**
   - 使用与 `RADISH_PUBLIC_URL` 完全一致的域名访问，不要混用 `localhost`
   - 验证：
     - [标准 OIDC 发现与 JWKS](../guide/gateway.md#oidc-discovery)均经公开 Gateway 返回本站 JSON，核对签发方、端点与签名公钥
     - 提供 Android 或 macOS 实例登录时，另核对 [Auth 实例 UUID](../guide/configuration.md#native-discovery) 和 `GET /connect/radish-instance`。基础 Compose 默认关闭此入口
     - `radish-client` 登录、回调、登出
     - `radish-console` 登录、回调、登出
     - `radish-scalar` 登录、回调、登出
     - 业务接口经 Gateway 转发后仍可正常返回
   - 若出现 `redirect_uri` 不匹配，优先检查：
     - 外部访问域名是否与 `RADISH_PUBLIC_URL` 一致
     - `OpenIddict__Server__Issuer` 是否已跟随 `RADISH_PUBLIC_URL`
     - 外层反代是否正确传递 `X-Forwarded-Proto` 与 `Host`

### 记录模板

上线前交付复核不再建议临时手写字段，统一复用：

- [M14 部署后最小复核记录模板](/records/m14-deployment-review-record-template)

最少应明确记录：

- 部署态组合、外部域名、镜像版本与证书来源
- `validate:baseline:host`、`check:host-runtime` 与 `collect:m14-host-record` 的执行结果
- `RADISH_PUBLIC_URL`、Issuer、反代头、`/health`、`/`、`/desktop`、`/console/`、`/scalar`
- `radish-client / radish-console / radish-scalar` 登录、回调、登出，以及 `userinfo` / 受保护接口结论

### 当前说明

- 本清单属于“上线前交付复核”，不阻塞当前“可发内部开发版”的判断
- 当前阶段若尚不具备真实 `RADISH_PUBLIC_URL`、Auth 证书或 Docker 镜像推送 / 部署条件，可先暂缓本清单；这表示“当前不阻塞”，不表示“真实外部联调已完成”
- 截至 `2026-04-06`，仓库已进入 `M15` 第一批；发布、部署、发布后最小复核与回滚的默认顺序统一以 [M15 最小交付与部署基线](/guide/m15-delivery-baseline) 为准
- 若后续只是常规功能迭代，仍优先使用 `validate:baseline` 与 `master` PR 质量门禁，不需要每次都执行本清单
- 若本轮问题已经落到宿主运行、自检或最小排障层，统一按 [M14 宿主运行首轮执行清单](/records/m14-host-runtime-checklist) 的顺序处理，不要把部署问题与代码回归问题混在一起排
- 若未来把 `Auth` 扩为多实例部署，OIDC 证书必须来自共享挂载目录、共享卷或外部密钥服务，不能让每个实例各自自动生成一套

## 文档系统部署

固定文档已统一收口到仓库 `docs/`，不再维护独立的 `radish.docs` 文档站，也不再建议通过 Gateway 额外挂载一个 `/docs` 站点。

### 当前推荐方案

1. 固定文档直接存放在 `docs/` 目录，按 `architecture/`、`guide/`、`frontend/`、`features/`、`deployment/`、`changelog/` 等分类维护。
2. 开关启用且所需表已就绪时，API 启动扫描 `docs/**/*.md`，排除 `README.md`，同步为只读固定文档，并重写站内链接与资源路径。
3. 正式 Web 的 `/docs` 展示固定文档与在线文档，`/desktop` 仅保留历史兼容入口。在线文档存入数据库。
4. 通过 `Document.ShowBuiltInDocs` 控制是否展示固定文档，便于其他站点复用时关闭项目内置文档。

补充约束：

- 固定文档启动同步当前依赖 `WikiDocument / WikiDocumentRevision` 表已存在。
- 若部署机上的主库仍未完成 `DbMigrate apply`，API 启动时会把固定文档同步记为“已跳过，请先执行 DbMigrate apply”，而不是继续抛缺表错误。
- 这类跳过日志不代表文档系统坏了，而是说明当前部署顺序不满足“先迁移、后启动宿主”的前置要求。

### 相关配置

```json
{
  "Document": {
    "ShowBuiltInDocs": true,
    "BuiltInDocsPath": "docs",
    "StaticAssetsRequestPath": "/docs-assets"
  }
}
```

### Gateway 常见入口（开发环境）

- `/` → 纯 Web 默认入口（radish.client，普通浏览器当前进入 `/discover`）
- `/docs` → 文档应用（radish.client）
- `/desktop` → WebOS 保留入口（radish.client）
- `/api` → 后端 API（Radish.Api）
- `/scalar` → Scalar API 文档 UI（转发到 Radish.Api 的 `/scalar`，`/api/docs` 为旧兼容路径）
- `/console` → 控制台前端（radish.console）

生产环境中，这些路径通常通过反向代理映射到 `{GatewayService.PublicUrl}`，例如：

- `https://radish.com/`、`https://radish.com/console` 等。

## 排查与清理
- 若构建时提示 SDK 版本不符，执行 `dotnet --list-sdks` 确认版本或在容器内设置 `DOTNET_NOLOGO=1` 以减少输出。
- 端口占用可通过 `docker compose ps` 或 `lsof -i :8080` 定位，调整 `ports` 映射即可。
- 清理旧镜像：`docker image prune -f`；清理多余卷：`docker volume prune`（慎用）。

## 后续镜像治理边界

当前真实交付仍以五个独立镜像和 `deploy/docker-compose*.yaml` 为准，不维护未落地的“两镜像多容器”草案。若未来因镜像复用、制品体积或资源治理重新立项，需先确认服务隔离、独立扩缩容、健康检查、资源限制与回滚边界，再新增专题设计；不得用草案替代本页记录的真实部署入口。
