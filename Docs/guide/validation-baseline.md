# 验证基线说明

> 本页说明现有验证入口、实际覆盖范围与使用方式。入口最初由 `M13` 收束；当前阶段以[当前进行中](/planning/current)为准。
>
> 关联维护入口：
>
> - [Repo Quality 故障分诊手册](/guide/repo-quality-troubleshooting)
> - [M14 宿主运行首轮执行清单](/records/m14-host-runtime-checklist)
> - [`PR -> master` 最小执行清单](/records/master-pr-minimal-checklist)

## 当前目标

复用现有验证资产，按改动风险选择检查，并区分静态检查、行为测试、宿主运行和发布证据；不将某个聚合脚本成功解释为所有产品线和运行场景都已通过。

## 已知覆盖限制（2026-09-06）

本节记录当前实现事实，来源为[全面审阅 R-01 / R-05 / R-06](/records/project-review-2026-09-06)。对应修复仍是[待确认候选](/planning/engineering-improvement-candidates)，本次只更新文档。

- **Client / Console 类型检查**：两者根 `tsconfig.json` 使用 `files: []` 与项目引用，普通 `tsc --noEmit` 实测检查文件数为 `0`；Console 的后续 strict 配置仅列出八个入口及其依赖。当前 `type-check` 聚合成功不代表两套应用与 Vite 配置均已检查。
- **已有构建保护**：Client / Console 的生产 build 使用 `tsc -b`；这一事实不修复 type-check 或 baseline 自身的覆盖缺口。Console app 仍为 `strict: false`，单独 strict 配置通过也不等于全量 strict。
- **Flutter**：通用 `Repo Quality` / `Candidate Quality` 没有执行 Flutter analyze、test 或平台构建；其既有本地与平台验收继续按下文专题入口执行，不能由 Web / .NET 候选成功代替。
- **测试证据类型**：源码文本断言用于静态约定，不能直接证明 DOM 交互、键盘焦点、异步竞态或真实设备行为。`check:docs` 检查文本与链接，不判断阶段状态是否新鲜。

在已有依赖可用的仓库根目录，可显式指定配置补充 Client / Console 检查；以下命令不安装依赖、不启动项目服务：

```bash
npm exec --no --workspace=radish.client -- tsc -p tsconfig.app.json --noEmit
npm exec --no --workspace=radish.client -- tsc -p tsconfig.node.json --noEmit
npm exec --no --workspace=radish.console -- tsc -p tsconfig.app.json --noEmit
npm exec --no --workspace=radish.console -- tsc -p tsconfig.node.json --noEmit
npm exec --no --workspace=radish.console -- tsc -p tsconfig.strict.json --noEmit
```

记录结果时分别注明聚合脚本、显式配置检查与未执行范围。后续修复检查编排并验证错误能够触发失败后，再移除对应限制并链接修复记录。

## 统一入口

根目录现提供以下命令：
```bash
npm run setup:hooks
npm run check:docs
npm run check:repo-hygiene
npm run check:repo-hygiene:candidate
npm run check:repo-hygiene:changed
npm run check:repo-quality:changed
npm run check:repo-quality:candidate
npm run check:repo-quality-contract
npm run check:dependency-security
npm run check:sensitive-literals
npm run lint:changed
npm run lint:staged
npm run collect:changed
npm run collect:changed:staged
npm run collect:tracked
npm run collect:m14-host-record
npm run collect:change-regression-record
npm run check:public-head-smoke
npm run check:frontend-server
npm run check:identity-impact
npm run check:identity-impact:staged
npm run check:backend-impact
npm run check:backend-impact:staged
npm run check:long-id-safety
npm run check:dotnet-warnings
npm run test:frontend
npm run validate:baseline
npm run validate:baseline:quick
npm run validate:baseline:host
npm run check:host-runtime
npm run validate:backend
npm run validate:identity
npm run validate:ci
npm run validate:candidate
```

对应关系：

- `setup:hooks`
  - 将 Git `core.hooksPath` 指向仓库内的 `.githooks`
  - 启用 `pre-commit` 与 `commit-msg` 本地拦截
- `check:docs`
  - 先校验 `AGENTS.md` 与 `CLAUDE.md` 全文逐字节一致，再通过 `./Scripts/check-docs.sh` 全量扫描 `Docs/` 与根目录 `README.md / SECURITY.md / CONTRIBUTING.md / CODE_OF_CONDUCT.md / AGENTS.md / CLAUDE.md / LICENSE`，包含未跟踪的新文档
  - 复用仓库卫生检查器，阻断非法 UTF-8、UTF-8 BOM、`U+FFFD`、常见乱码特征、错误换行和缺失末尾换行；该专用入口不输出篇幅治理提醒
  - 同时检查 Markdown 中指向仓库文件或目录的本地相对链接；外部 URL、页内 anchor、正式站内绝对路由和 fenced code 示例不按本地文件误判
- `check:repo-hygiene`
  - 全量检查仓库已跟踪文本文件的 UTF-8 / BOM / 换行符 / 末尾换行 / 尾随空格
  - 适合治理历史文本问题时使用
- `check:repo-hygiene:candidate`
  - 全量扫描所有已跟踪文件，并以 `Scripts/repo-hygiene-baseline.json` 记录的已审计问题为预算
  - 历史问题允许持续下降，但新增文件或新增问题指纹会阻断候选验证
- `check:repo-hygiene:changed`
  - 检查当前 worktree 的 staged、unstaged 与未跟踪文件文本卫生，忽略符合 `.gitignore` 的本地文件
  - 适合日常本地最小验证；远程 `Repo Hygiene` 使用带历史预算的全仓扫描
- `check:repo-quality:changed`
  - 依次执行 changed-only 仓库文本卫生与全量文档治理
  - 作为本地 `validate:ci` 的 Repo Hygiene 对齐入口，确保新建未跟踪文件和根目录治理文档不会漏检
- `check:repo-quality:candidate`
  - 依次执行带历史预算的全仓文本卫生与全量文档治理
  - 作为远程 `Repo Hygiene` 和本地候选验证的统一入口
- `check:repo-quality-contract`
  - 校验 `.github/workflows/repo-quality.yml` 的六个组件与聚合 job、`.github/rulesets/master-protection.json` 的单一 required check、本地 `validate:ci`、单人审批数和 CI-only 门禁是否仍然一致
  - 适合在调整 workflow job、ruleset required checks 或本地 `Repo Quality` 复现入口时先做轻量自校验
- `check:dependency-security`
  - 联网执行 `npm audit --omit=dev --json` 与 NuGet 直接 / 传递依赖漏洞审计
  - npm 或 NuGet 存在 High / Critical 时失败；命令失败、审计源不可用或 JSON 无法解析时同样失败
  - 用于手动诊断依赖，按需单独执行。常规 .NET restore 保留 SDK 默认的 NuGet 审计行为
- `check:nuget-notices` / `check:nuget-notices:self-test`
  - 前者校验重点 NuGet 材料、派生 MSBuild 映射、宿主索引与四宿主现有 assets；后者使用临时副本验证缺失、篡改、版本 / 宿主漂移、目标路径和清理边界，不 restore 或启动服务
  - 材料变更经审查后使用 `node Scripts/check-nuget-notices.mjs --write --assets` 重建派生文件；可追加 `--source-root=<原始材料目录>` 核对原始 SHA256 与规范化关系，目录布局为小写 package ID / version / 文件名
  - notices 的 MSBuild 校验本身无需 Node；四宿主正常 build / publish 还执行下述 SQLite Node 门禁。材料覆盖原[接线方案](../features/nuget-notices-distribution-plan.md)及后续 SQLite 六组件，不等于全生态发行审核，也未增加独立 CI job
- `check:sqlite-native:self-test` / `Scripts/check-sqlite-native.mjs`
  - 自测覆盖第二来源、退出包返回、版本漂移、缺失 / 损坏 native、旧输出和 deps 不一致；`Scripts/build/sqlite-native.targets` 在 SDK 冲突消解前检查原始 assets，四宿主 / Tests build 与四宿主 publish 检查真实输出
  - 检查使用 Node 24；四宿主 Dockerfile 的构建阶段提供 Node，最终运行镜像不增加 Node。完整版本与 SHA256 输入见 `Scripts/sqlite-native-contract.json`，不添加 ExcludeAssets、复制优先级或警告抑制来选取胜者
  - 每份产物单独使用 `node Scripts/run-sqlite-runtime-probe.mjs --compile-from=<宿主输出> --host=<宿主名> --scratch=<全新case目录>` 编译，再以 `--output=<同一宿主输出> --host=<同一宿主名> --scratch=<同一case目录>` 执行。探针按固定宿主能力选择公共 / EF / Hangfire 源码，从原 deps 的托管 runtime 资产选择引用；不把 Windows 原生 DLL 当作托管引用。临时 SDK 工程无 PackageReference，保留严格编译。清单绑定 host、SDK、源码 / 引用 / 其他根目录 DLL、原 deps / runtimeconfig 和探针 hash，执行前核对，拒绝跨产物复用；运行时仍使用原宿主依赖图，探针仅暂存于原输出旁，结束即删除
  - 探针固定覆盖 API 四 mode、Auth / DbMigrate 三 mode、Gateway 两 mode（Microsoft / SqlSugar 共用，EF / Hangfire 按宿主能力）；依赖缺失直接失败。检查包括首用路径、实际模块路径与 hash；Hangfire 只在临时 storage 和专用队列执行探针成功 / 重试，不启动宿主或监听端口。它仍属于需当前任务明确授权的运行验证，不并入日常默认门禁；不同平台和最终镜像各自验收，见[SQLite 方案](../features/sqlite-native-unification-plan.md)
  - 模块识别组件区分原生映像与具有明确 PE / CLR 身份的托管 provider；精确核对平台名称 / 格式，空、多模块、重复枚举或未知候选均失败，不去重放行。`module-inventory.json` 在判断前保存实际名称、路径、加载地址、可读取的 hash 与分类 / 错误，并随失败证据保留；原来源 / 实际路径 / hash / 版本门禁保持。Tests 直接链接同一识别源码，新增 22 项用例随 `SqliteNativeContractTests` 进入现有 filter；本机夹具与 macOS 运行不替代 Windows 验收，见[成组方案第 9 节](../features/sqlite-hosted-validation-repair-plan.md#windows-module-probe-followup)
  - MSBuild 参数行为夹具：`node Scripts/ci/check-sqlite-msbuild-argv.mjs --scratch=<全新目录> --evidence=<证据目录>`；真实 Exec → Node，覆盖 sources / build / publish、普通 / RID、特殊路径及末尾分隔符。Windows 额外检查盘符根 / UNC 字符串；本机通过不能替代 Windows runner。托管修正范围见[成组方案](../features/sqlite-hosted-validation-repair-plan.md)
  - GitHub 的 SQLite 平台专项验证 Linux x64 与 Windows x64。macOS 原生 SQLite 改为在 Intel Mac 上验证。使用现有精确工具 Node `24.22.2`、.NET SDK `10.0.403` 和 Rust `1.96.0`，以明确批准的提交运行 `EXPECTED_HEAD_SHA=<已批准的完整提交> node Scripts/ci/validate-sqlite-platform.mjs --mode=local-native --rid=osx-x64`。执行器在独立临时目录归档指定提交，复用原生加载、测试、发布和探针验证，结束后仅留合成证据。Apple Silicon 或 Rosetta 的结果不能代替原生 Intel Mac 的验证。
- `check:sensitive-literals`
  - 扫描 Git 已跟踪文件和未忽略的工作区新文件，阻断完整 JWT、硬编码 Bearer Token 与私钥 PEM 头
  - 只报告文件、行号和规则，不回显命中值；环境变量、模板变量、占位值和 `invalid_token` 测试值不会被误判
  - 规则自测与全仓扫描均已接入 `validate:baseline:quick`，因此同时进入本地 `validate:ci` 和远程 `Baseline Quick`
- `lint:changed`
  - 只对当前变更中的前端脚本文件执行 `eslint`；当前脚本覆盖 UI / Client / Console，未收录 `@radish/http`。触达 HTTP workspace 时另行执行 `npm run lint --workspace=@radish/http`，不能把 changed-only 通过视为 HTTP 已检查
  - 适合日常本地最小验证；远程 `Frontend Lint` 对四个 Web workspace 执行全量零 warning lint
- `lint:staged`
  - 只对 staged 变更中的前端脚本文件执行 `eslint`
  - 适合提交前先看“这次准备提交的文件”是否通过
- `collect:changed`
  - 统一输出当前 staged、unstaged 与未跟踪文件列表，忽略符合 `.gitignore` 的本地文件
  - 适合排查“当前 CI / changed-only 脚本到底看到了哪些文件”
- `collect:changed:staged`
  - 统一输出 staged 变更文件列表
  - 适合与本地 hooks、提交前自检对齐
- `collect:tracked`
  - 统一输出仓库当前所有 tracked files
  - 适合排查全量文本卫生或脚本命中范围
- `collect:m14-host-record`
  - 汇总 `validate:baseline:host` 与 `check:host-runtime` 已落盘的 Markdown 报告，默认输出 `.tmp/m14-host-maintenance-record.md`
  - 适合把启动前与启动后的 `M14` 结论沉淀成维护记录
- `collect:change-regression-record`
  - 汇总批次级自动化报告，生成一份可直接贴进 PR 或回归记录的 Markdown
  - 默认读取 `.tmp/validate-ci-report.md` 并输出 `.tmp/change-regression-record.md`
  - `baseline / host / M14` 报告需显式传入，避免误吃历史 `.tmp` 文件
  - 会复用当前 changed files 判定后端与身份语义影响面，把命中原因与失败归类一并写进记录
- `check:public-head-smoke`
  - 运行公开详情 HTML head 首包 smoke 检查
  - 默认检查 `/robots.txt`、`/sitemap.xml` 与公开详情 head；详细用法见 [公开详情 Head Smoke 验收](/guide/public-head-smoke)
- `check:frontend-server`
  - 通过原始 HTTP 请求验证生产前端静态服务器的 client、console 与 `/healthz` 入口
  - 覆盖 `//`、非法百分号编码、absolute-form 等异常请求目标，确保返回 `400` 后进程仍可继续服务，并阻断查询参数进入拒绝日志
- `check:identity-impact`
  - 只判定“当前变更是否命中身份语义影响面”
  - 默认同时输出命中文件与命中原因类别，便于直接回写 PR / 维护记录
  - 适合与 GitHub Actions 的 `Identity Guard` 按改动范围触发逻辑对齐
- `check:identity-impact:staged`
  - 只判定 staged 变更是否命中身份语义影响面，适合提交前判断是否需要追加 `validate:identity`
- `check:backend-impact` / `check:backend-impact:staged`
  - 判定当前 worktree 或 staged 变更是否命中后端 / API 影响面，适合与 GitHub Actions 的 `Backend Guard` 对齐，命中后追加 `validate:backend`
- `test:frontend`
  - 运行 `@radish/http`、`@radish/ui`、`radish.client` 与 `radish.console` 的现有测试资产
- `check:dotnet-warnings`
  - 以 `--warnaserror` 构建 `Radish.slnx`，用于候选前阻断新增编译 warning
- `validate:baseline`
  - 运行生产迁移发布编排与前端静态服务器合约测试
  - 调用 `@radish/http`、`@radish/ui`、`radish.client` 与 `radish.console` 的 `type-check` 脚本；Client / Console 的实际覆盖限制与补充命令见上文
  - 运行四个前端 workspace 的现有测试；`radish.client` 以 `--test-isolation=none` 兼容受限环境
  - 运行高置信敏感字面量规则自测与全仓扫描
  - 运行时间语义增量防回归扫描，禁止业务源码超过 baseline 新增 `DateTime.Now / Today / DateTimeOffset.Now`
  - 运行 `Console` 权限链路扫描
  - 运行 Repo Quality contract 自校验
    - 确保 workflow job 名、ruleset required checks 与本地 `validate:ci` 没有再次分叉
  - 运行身份语义 impact 判定自校验
    - 确保 `check:identity-impact` 与 `Identity Guard` 的命中规则未因脚本或文档入口调整而漂移
  - 运行身份语义防回归与外部 LongId 字符串安全扫描
    - 运行时代码是否重新散落 `FindFirst/FindAll/ClaimTypes/User.IsInRole` 等原始 Claim 读取
    - `Radish.Auth` 协议输出侧是否试图恢复 `ClaimTypes.NameIdentifier / ClaimTypes.Name / ClaimTypes.Role / TenantId / jti` 等历史双写承诺
  - 运行后端 `build`
  - 运行后端 `test`
- `validate:baseline:quick`
  - 运行产品版本、生产迁移发布编排、前端静态服务器和镜像漏洞策略的轻量合约测试
  - 调用四个 Web workspace 的 `type-check` 脚本；Client / Console 的实际覆盖限制与补充命令见上文
  - 运行 `@radish/http`、`@radish/ui`、`radish.client` 与 `radish.console` 的现有 node 测试；不运行 full 模式的后端构建与测试
  - `Console` 权限链路扫描
  - Repo Quality contract 自校验
  - 身份语义 impact 判定自校验
  - 身份语义防回归与外部 LongId 字符串安全扫描
- `validate:baseline:host`
  - 等同于 `validate:baseline`
  - 额外追加 `DbMigrate doctor` / `verify` 只读自检（复用前序构建产物，不重复 build）
  - 当前也是 `M14` 的默认宿主验证入口
  - 当前已补启动前分流提示：若失败落在默认基线 / `doctor` / `verify` 任一层，会分别提示先修代码回归、配置连接定义或数据库前置，而不是直接跳到运行态排障
  - 当前也已支持 `--report` / `--report-file <path>`，可把启动前验证结果收敛为固定 Markdown 报告或直接落盘
  - 当前其 `Summary` 会固定补 `Route / TriageScope / TriageCode / NextStage` 四个摘要字段，便于与启动后报告直接串联
- `check:host-runtime`
  - 运行态健康检查入口
  - 默认检查 `Gateway / Api / Auth` 的 `/health`
  - 适合在宿主已经启动后，快速判断问题是“宿主没起来”还是“已起来但链路异常”
  - 当前失败时会附带分类提示，例如端口未监听、TLS、超时、宿主自报 `Unhealthy` 或一般 HTTP 状态异常
  - 当前三个宿主都保持“`/health` 最小探活、`/healthz` 结构化明细”的分层语义
  - 如需在失败时顺手带出失败宿主的 `/healthz` 关键摘要，可执行 `npm run check:host-runtime -- --details`
  - 支持 `--report / --report-file <path>`，报告摘要字段和 `validate:baseline:host` 保持同一套分诊口径
- `validate:identity`
  - 身份语义专题聚合入口，不替代默认 baseline
  - 分别执行运行时散点 Claim 读取、协议输出回退风险与外部 LongId 字符串安全扫描；外部 LongId 字符串安全扫描已作为固定子项接入，覆盖 Console / Web / Flutter 高信号外部 ID、ID 集合类型与数值化转换口径，并按 Windows 与 macOS / Linux 分流脚本入口
  - 运行身份语义后端定向测试，覆盖 `ClaimsPrincipalNormalizer`、`HttpContextUser`、`AccountController`、`AuthorizationController`、`UserInfoController`，以及 API JWT audience、Auth transport security、Gateway Forwarded Proto 和 compose 暴露面契约
  - [Gateway 标准发现与 JWKS 测试](../../Radish.Api.Tests/Security/OidcMetadataGatewayTests.cs)在内存中使用实际 YARP 路由配置、OpenIddict 与临时密钥，按 `jwks_uri` 核对签名公钥，同时验证公开源、方法、路径和上游故障。真实 HTTPS 入口的[运行验收](./authentication.md#oidc-gateway-check)单独执行
- `validate:backend`
  - 后端 / API 专题聚合入口，不替代默认 baseline
  - 运行 `dotnet build Radish.slnx -c Debug --warnaserror` 与 `dotnet test Radish.Api.Tests`；远程 `Backend Guard` 固定提供 PostgreSQL 17，不会把环境集成测试静默跳过；所有带 `Database=PostgreSQL` trait 的测试类由约束测试强制进入独占 collection，避免 SqlSugar CodeFirst 进程级状态并发串扰不同 schema
- `validate:ci`
  - 本地复现当前 `Repo Quality` 的最小执行面
  - 依次运行 `check:repo-quality:changed`（changed-only 文本卫生 + 全量文档治理）、`lint:changed`、`validate:baseline:quick`
  - 再按 `check:backend-impact` 的同源规则决定是否追加 `validate:backend`
  - 再按 `check:identity-impact` 的同源规则决定是否追加 `validate:identity`
  - 本地门禁复用同一份 Repo Quality contract 并保留 changed-only 快速反馈；远程改用全仓卫生预算与全量前端 lint，由同一 workflow 内的 `Candidate Quality` 汇总
  - 当前也已支持 `--report` / `--report-file <path>`，可把批次级本地门禁结论直接收成固定 Markdown 报告，回写到 `PR -> master` 的回归记录或 PR 描述
- `validate:candidate`
  - 候选前依次执行全量仓库卫生预算、全量前端零 warning lint 与 warning-as-error baseline，LongId 检查包含在 baseline 内
  - `.github/workflows/candidate-quality.yml` 供手动与 Docker tag 复用。`PR -> master` 由 `repo-quality.yml` 的单一 required check `Candidate Quality` 汇总六个并行组件
  - 远程门禁在 PostgreSQL 17 服务下运行环境集成测试，确保数据库迁移与 Repository 专题不会因普通本地入口缺少连接而被跳过
  - PR 保留 Linux 双架构 API 镜像构建与自检。Docker Images workflow 在实际推送 GHCR 前扫描五个镜像的 amd64 和 API 的 arm64，`CRITICAL` 和已有修复版本的 `HIGH` 默认阻断。无修复 `HIGH` 留痕，成功推送的镜像包含 SBOM、provenance 和版本 / revision / source 标签。例外和报告规则见[镜像漏洞门禁分层](/guide/image-vulnerability-gate)

## 分层使用建议

### 本地页面复核入口

浏览器复核、人工联调和集成链路默认优先访问 Gateway：

```text
https://localhost:5000
https://localhost:5000/console/
```

`http://localhost:3000` 与 `http://localhost:3100` 只作为 Vite dev server 直连端口，用于 HMR、前端资源路径或局部 UI 调试。直连 Console dev server 时必须带 `/console/` base，例如 `http://localhost:3100/console/`。

涉及用户真实路径、登录回跳、Console 管理后台、公开壳层、API 转发、静态资源路径或部署口径时，不要默认绕过 Gateway 直接访问前端 dev server。页面真实联调和浏览器 smoke 不作为每个本地提交或每个低 / 中风险设置批次的默认前置门槛；默认在较大阶段推进完成、准备合并到 `master`、发布候选整备或用户可见页面明显变化时集中执行。执行 smoke 时仍同时覆盖 PC 与移动端视图，完整规则见 [页面真实联调与浏览器 Smoke 规则](/guide/browser-smoke)。

### 0. 执行粒度约定

当前仓库的验证与留痕，默认按“开发中 / 准备合并 / 发布部署”三种粒度区分，而不是把同一套重流程压到每一次本地提交：

- 开发中的本地连续提交：
  - 目标是快速发现明显回归
  - 默认只做必要验证，不要求每次都补回归记录
- 准备发起 `PR -> master` 的改动批次：
  - 目标是给出“这一批内容是否具备合并条件”的工程结论
  - 此时再补批次级回归记录、门禁对齐与必要的专题说明
- 正式发布 / 部署 / 回滚：
  - 目标是形成真实可追溯事实
  - 必须保留发布记录、部署后最小复核记录，以及回滚事实或回滚预案

换句话说：

- `commit` 是开发粒度，不等于交付粒度
- 回归记录默认对应“准备合并的一批改动”
- 发布 / 部署留痕默认对应真实环境动作

不要把“每次本地提交都补完整记录”当成默认要求，否则会明显拖慢日常开发效率。

### 0.1 对外 ID 参数额外检查

涉及公开路由、通知 `extData`、窗口参数、分享链接、浏览记录回跳或其他深链参数时，除默认自动化外，当前还应额外人工确认：

- 对外对象 ID 是否仍被解析为前端 `number`
- 大整数 ID 是否在解析、序列化、回写 URL 或透传 app params 时保持原始字符串
- 若导航 JSON 由服务端内部自行 `JsonSerializer` 生成，需额外确认其中的对象 ID 是否已显式写成字符串；不能默认依赖 API / SignalR 的全局 `long -> string` converter
- forum 当前主线相关入口若命中上述场景，默认按阻断级回归处理，因为仓库里已经发生过 Snowflake 大整数被截断导致“对象存在但打开失败”的真实故障

当前批次与 forum 主线直接相关的人工确认面：

- 公开阅读：`/forum/post/:postId` 直链在移动公开壳层下打开时，帖子 ID 保持原始字符串；该参数可为 `Post.PublicId` 或旧 long 字符串，新增分享 / 回流入口默认优先生成 `PublicId` 路径
- 通知跳转：通知中心点击 forum 相关通知时，优先消费字符串化 `extData.postPublicId`，缺失时再回退旧 `postId` 字符串；不因大整数 ID 被前端当作 `number` 拒绝
- 浏览回跳：个人主页浏览记录、桌面最近浏览和 Flutter 最近访问命中 forum / docs 时，`routePath / targetId` 回跳不再经过 `Number(...)` 降精度，且优先使用 `postPublicId / targetSlug / PublicId` 回到详情
- 我的轻回应回看：WebOS 与 Flutter 从“我的轻回应”回到帖子详情时，优先使用 `VoPostPublicId`，旧 `VoPostId` 只作为字符串 fallback；详情加载成功后再使用真实内部 `VoId` 访问评论、轻回应和定位接口
- 深链 / 窗口参数：`openOrReuseApp('forum', appParams)` 与 forum 窗口首屏解析对 `postPublicId / postId / commentId` 继续保持字符串口径，先用 `postPublicId` 或旧 `postId` 确定帖子，再用 `commentId` 做评论定位
- 可见文案：公开分享、通知、最近阅读、我的轻回应、个人公开页回跳和 forum 详情普通文案不应展示长帖子 ID、评论 ID、作者 ID 或分类 ID；旧 long 只承担兼容打开或内部定位
- 列表补查：公开列表、桌面列表与搜索结果若批量补查 forum 神评预览，返回对象的 `postId` 键不得再经 `Number(...)` 转回前端映射，否则大整数帖子会出现“帖子可读但神评摘要丢失”的隐性回归
- 通知附加对象：forum 相关通知若在 `extData` 里附带额外业务对象 ID（如 `lotteryId`），这些字段也必须由服务端显式序列化为字符串，不能只保证主 `postId` 正确而让附加 ID 继续落成 JSON number

当前批次与个人公开页首批直接相关的人工确认面：

- 公开个人页：`/u/:id` 直链在公开壳层下打开时，`id` 可以是 `usr_...` PublicId 或旧 LongId 字符串，均不得被前端数值化；旧 LongId 加载成功后应 replace 到 `/u/usr_...`，PublicId 路由刷新仍应正常读取同一用户
- 分页规范化：`/u/:id` 的 `tab / page` 会稳定回写到 URL；若直接打开越界页码，当前会 replace 收口到最后一页，而不是停留在空页 URL
- forum 作者跳转：公开 forum 列表、帖子详情与评论作者入口跳到 `/u/:id` 时，优先使用 `User.PublicId`；缺少公开标识时仍不因大整数用户 ID 被前端当作 `number` 而打开失败
- 公开个人页回跳：从公开个人页点击帖子 / 评论对应入口跳回 `/forum/post/:postId` 时，`postId` 继续保持字符串口径
- 登录态识别：直接打开 `/u/:id` 时，公开壳层也会完成认证初始化；登录用户查看自己主页时，不会因为 `userStore` 未预热而误显示关注按钮
- 公开个人页分享：`/u/:id` 顶部复制入口应优先复制 `/u/usr_...` canonical 链接，不包含 `/desktop`、窗口参数或临时来源状态；嵌入浏览器 / 权限受限上下文应走同步 textarea fallback，避免误报复制失败

当前批次与公开榜单首批直接相关的人工确认面：

- 公开榜单：`/leaderboard` 与 `/leaderboard/:type` 直链在公开壳层下打开时，会直接进入榜单阅读页，而不是回到桌面 `Shell`
- 类型切换：切换不同榜单类型后，URL 会稳定回写到对应规范路径；默认经验榜单收口到 `/leaderboard`，其他榜单继续落到 `/leaderboard/:type`，刷新后仍能恢复当前榜单
- 经验展示：默认经验榜单页 `/leaderboard` 当前会额外补一块只读的“经验体系公开展示”说明区；兼容直链 `/leaderboard/experience` 会自动收口回 `/leaderboard`，且不会把“我的经验明细 / 经验交易记录”搬进公开壳层
- 用户跳转：用户类榜单点击排行项时，优先使用 `voUserPublicId` 跳到 `/u/usr_...`；缺少公开标识时才用旧 `voUserId` 字符串兼容，不因大整数用户 ID 被前端当作 `number` 而打开失败
- 榜单回跳：从 `/discover` 或公开榜单进入 `/u/usr_...` 后，返回动作会优先回到原榜单与公开来源链路，而不是异常跳桌面或退回其他专题默认页
- 登录增强：直接打开 `/leaderboard` 时，公开壳层也会完成认证初始化；登录用户在用户类榜单下可见“我的排名”，未登录或商品类榜单不会误显示该信息
- 商品只读边界：热门商品榜单本身只做公开排行阅读；商品行可以进入公开商品详情，但不得直接发起购买或跳到订单、背包、资产和其他账号工作流，购买仍只由商品详情的登录回流入口承接

当前批次与公开商城浏览首批直接相关的人工确认面：

- 公开商城首页：`/shop` 直链在公开壳层下打开时，会直接进入公开商城首页，而不是回到桌面 `Shell`
- 列表状态：`/shop/products` 的 `category / q / page` 会稳定回写到 URL，刷新后仍能恢复商品列表上下文
- 详情直链：`/shop/product/:productId` 直链在公开壳层下打开时，会直接进入只读商品详情，而不是要求先登录或回落桌面窗口
- 来源返回：从 `/discover` 或 `/shop/products` 进入 `/shop/product/:productId` 后，详情页返回动作会优先回到原公开来源，而不是一律退回默认商品列表
- 来源返回持久化：公开详情来源返回状态保存在 `history.state`，刷新或浏览器历史恢复后仍应保留来源返回语义，但复制链接、canonical、Open Graph 和 sitemap 不应带入该状态
- 外部 ID：公开商品详情路由与前端读取链路不会把外部 `productId` 强制扩大成前端 `number`，刷新和回跳时保持原始字符串口径
- 可见文案：公开商品详情 head title / description、最近浏览卡片和回流提示不应直接回显旧 long `productId`；`/shop/product/:productId` 仍作为当前兼容 canonical 与打开路径保留
- 公开详情购买意图：公开商品详情 canonical 仍为 `/shop/product/:productId`；登录后继续购买使用 `/shop/product/:productId?intent=purchase`，该 intent 不进入 canonical、Open Graph 或 sitemap
- 登录后购买回流：未登录用户从公开商品详情触发购买时，应保存 `/shop/product/:productId?intent=purchase` 一次性返回路径；OIDC 回调成功后恢复到原商品详情，随后购买按钮继续走登录态购买流程
- 订单 / 背包正式 Web：`/shop/orders`、`/shop/order/:orderId`、`/shop/inventory` 要求登录后消费，匿名态不应误显空订单或空背包；购买成功和订单通知应优先进入正式 Web 订单详情
- WebOS 深链兼容：`/desktop?app=shop&productId=...`、`orderId=...`、`view=orders`、`view=inventory` 仍作为历史工作台深链保留，但不作为普通浏览器默认购买回流验收目标

当前批次与公开社区分发页首批直接相关的人工确认面：

- 公开分发页：`/discover` 直链在公开壳层下打开时，会直接进入公开社区分发页，而不是回到桌面 `Shell`
- 聚合跳转：forum / docs / leaderboard / shop 四个区块里的卡片与“查看全部”入口会继续落在 Public Content Shell，不会跳桌面或带出多窗口语义
- 来源返回：从 `/discover` 进入 `/forum/post/:postId`、`/docs/:slug` 或 `/shop/product/:productId` 后，详情页返回动作会优先回到 `/discover`，而不是退回各专题默认列表
- 统一入口：forum / docs / leaderboard / shop / `u/:id` 顶部的“社区发现”轻入口会稳定回到 `/discover`，不会异常跳桌面或丢失公开壳层样式
- 真实链接：公开内容卡片和用户内容入口保留真实公开 `href`；普通点击可保留来源返回，新标签打开和复制链接不应丢到桌面或带入来源状态
- 只读边界：公开分发页当前只承载公开内容分发与只读跳转，不扩展登录后工作台动作、桌面治理入口或其他重交互能力

当前批次与 forum 公开详情轻参与直接相关的人工确认面：

- 详情直链：`/forum/post/:publicId` 或旧 long 兼容路径在公开壳层下打开时，会直接进入公开帖子详情，不回退到桌面 `Shell`
- 匿名阅读：未登录状态可以阅读正文、轻回应墙和评论树
- 登录回流：匿名用户触发轻回应、根评论、回答、作者编辑或历史查看时，只保存 `/forum/post/:postId?intent=quickReply|comment|answer|edit|history` 一次性返回路径；OIDC 回调后回到同一详情并聚焦对应输入区
- 发帖入口：`/forum/compose` 未登录访问应保存正式 Web 返回路径，登录后回到发帖现场；发帖成功后进入正式 Web 帖子详情
- 登录参与：已登录用户可在公开详情直接发布轻回应和两级回帖，并执行帖子 / 回帖点赞与 reaction；成功后按服务端回包和实时事件更新局部状态
- 分享边界：复制链接、canonical、OpenGraph、JSON-LD 和 sitemap 不携带 `intent`、`commentId`、来源状态或桌面窗口参数
- 工作台边界：公开详情不新增点赞 / reaction 专属 intent，也不承接投票提交、删除、举报治理和完整通知中心；WebOS 三栏工作台、Dock、窗口参数和 `openApp` 语义不迁入正式 Web 作者态

当前批次与 forum 公开分类首批直接相关的人工确认面：

- 分类直链：`/forum/category/:categoryId` 直链在公开壳层下打开时，会直接进入公开分类阅读页，而不是回到桌面 `Shell`
- 路由收口：旧 `/forum?category=...` 链接继续兼容，但会稳定收口到 `/forum/category/:categoryId`，刷新后仍能恢复当前分类、排序与分页状态
- 分类上下文：公开分类页会展示分类标题、简介或兜底描述，以及帖子数等只读上下文；分类资料读取失败时会给出只读降级提示
- 分类异常态：不存在或不可访问的 `categoryId` 会给出公开壳层状态页，而不是静默回退到全部帖子或空白页
- 范围边界：公开分类首批当前只承载分类阅读；标签点击会继续回落到公开标签直达，进入公开详情后才允许登录后轻回应、两级回帖、点赞与 reaction；分类页自身不开放发帖、评论回复、点赞或其他桌面互动动作

当前批次与 forum 公开搜索首批直接相关的人工确认面：

- 搜索直链：`/forum/search` 直链在公开壳层下打开时，会直接进入公开搜索页，而不是回到桌面 `Shell`
- URL 回写：关键词、排序、时间范围与分页会稳定回写到 `q / sort / range / start / end / page`，刷新后仍能恢复当前搜索上下文
- 返回链路：从公开搜索结果进入 `/forum/post/:postId` 后，返回时会回到原来的搜索结果，而不是丢失到默认列表
- 外部 ID：公开搜索结果点击帖子、作者与详情内回跳时，`postId / userId` 继续保持字符串口径，不因大整数被前端当作 `number` 而打开失败
- 列表补查：公开搜索结果读取批量神评预览返回值时，帖子 ID 键不会再经 `Number(...)` 转回前端映射，避免大整数帖子出现“搜索结果可读但神评摘要丢失”
- 范围边界：公开搜索首批当前只承载关键词检索、时间范围过滤、排序分页与帖子详情阅读；标签点击会继续回落到公开标签直达，进入公开详情后才允许登录后轻回应、两级回帖、点赞与 reaction；搜索页自身不开放发帖、评论回复、点赞或其他桌面互动动作

当前批次与 forum 公开标签首批直接相关的人工确认面：

- 标签直链：`/forum/tag/:tagSlug` 直链在公开壳层下打开时，会直接进入公开标签阅读页，而不是回到桌面 `Shell`
- 标签 canonical：若通过旧中文标签名或其他非 canonical slug 打开公开标签页，当前会在读取成功后回写到稳定的 ASCII canonical 路径
- URL 回写：标签页的 `sort / page` 会稳定回写到 URL，刷新后仍能恢复当前标签上下文
- 返回链路：从公开标签列表进入 `/forum/post/:postId` 后，返回时会回到原来的标签结果，而不是丢失到默认列表
- 标签异常态：不存在或不可公开访问的 `tagSlug` 会给出只读状态页，而不是静默回退到全部帖子列表
- 标签跳转：公开列表卡片、帖子详情中的标签点击会统一跳到 `/forum/tag/:tagSlug`，不再停留在纯展示文本
- 结构化类型直达：公开列表卡片、帖子详情中的“问答 / 投票 / 抽奖”徽标当前会统一跳到 `/forum/question`、`/forum/poll` 与 `/forum/lottery`
- SQLite 本地稳定性：若本轮同时改到公开标签 slug 解析、仓储通用读查询或后台作业读取链路，宿主重启后需额外确认 `ShopJob / PostLotteryJob` 不再出现 `reader is closed / FieldCount when reader is closed`，并确认公开标签直链不会再触发 `near \"(\": syntax error`
- 范围边界：公开标签首批当前只承载标签上下文、帖子列表阅读、排序分页与帖子详情阅读，进入公开详情后才允许登录后轻回应、两级回帖、点赞与 reaction；标签页自身不开放标签关注、标签订阅、发帖、评论回复、点赞、投票或其他桌面互动动作

当前批次与 forum 公开结构化类型直达直接相关的人工确认面：

- 类型直链：`/forum/question`、`/forum/poll` 与 `/forum/lottery` 直链在公开壳层下打开时，会直接进入对应公开类型列表，而不是回到桌面 `Shell`
- 排序规范：类型页 `sort` 参数会按类型约束自动规范化；问答页仅接受 `newest / pending / answers`，投票页仅接受 `newest / hottest / votes / deadline`，抽奖页仅接受 `newest / hottest`，非法排序值会 replace 收口到对应默认值
- 分页规范化：类型页 `page` 会稳定回写到 URL；若直接打开越界页码，当前会 replace 收口到最后一页，而不是停留在空页 URL
- 返回链路：从公开类型列表进入 `/forum/post/:postId` 后，返回时会回到原来的类型结果，并保留 `sort / page` 上下文，而不是丢失到默认列表
- 类型跳转：公开列表卡片、帖子详情中的“问答 / 投票 / 抽奖”徽标会统一跳到对应公开类型列表，不再停留在纯展示徽标
- 范围边界：公开类型页首批当前只承载结构化帖子列表阅读、排序分页与帖子详情阅读，进入公开详情后才允许登录后轻回应、两级回帖、点赞与 reaction；类型页自身不开放提问、发起投票、参与抽奖、评论回复、点赞、投票提交或其他桌面互动动作

当前批次与 docs 公开阅读首批直接相关的人工确认面：

- 目录直链：`/docs` 直链在公开壳层下打开时，会直接进入公开文档目录，而不是回到桌面 `Shell`
- 详情直链：`/docs/:slug` 直链在公开壳层下打开时，会直接进入公开文档正文阅读，而不是要求先进入桌面文档应用
- 目录回跳：从 `/docs` 进入 `/docs/:slug` 后，返回时会回到原目录浏览态，并保持目录滚动位置，而不是回退成桌面窗口或异常丢失浏览态
- 来源返回：从 `/discover` 进入 `/docs/:slug` 后，详情页返回动作会优先回到 `/discover`，而不是退回 docs 默认目录
- canonical 与兼容路径：旧 `__documents__` 链接、非 canonical slug 与保留字冲突路径会继续落在公开 docs 壳层；普通文档会收口到 canonical 公共路径，不会误落到错误路由
- 可见文案：旧 `/wiki/doc/{id}` / `/docs/{id}` long 兼容路径只用于打开能力，公开 docs 详情、Flutter 文档上下文和桌面最近浏览不应把 long 数字路径当作可读标题或说明展示
- 只读边界：公开 docs 首批当前只承载目录浏览、正文阅读、文档内链跳转与最小分享能力，不开放编辑、发布、回收站、版本历史或其他桌面治理动作

当前批次与 docs 公开搜索首批直接相关的人工确认面：

- 搜索直链：`/docs/search` 直链在公开壳层下打开时，会直接进入公开搜索页，而不是回到桌面 `Shell`
- URL 回写：关键词与分页会稳定回写到 `q / page`，刷新后仍能恢复当前搜索上下文
- 返回链路：从公开搜索结果进入 `/docs/:slug` 后，返回时会回到原来的搜索结果，而不是丢失到默认目录
- 文档详情：搜索结果点击进入详情后，正文、元信息与只读边界保持和公开阅读首批一致，不误出现编辑、发布、回收站或版本历史入口
- 内链兼容：正文里的 docs 内链继续优先落在公开 docs 壳层；若命中保留字冲突，仍能通过兼容路径进入正确文档
- 范围边界：docs 公开搜索首批当前只承载关键词检索、结果分页与正文阅读，不开放分享入口、管理态筛选或其他桌面治理动作

当前批次与 docs 公开分享入口首批直接相关的人工确认面：

- 分享入口：打开 `/docs/:slug` 时，公开详情页会展示“复制链接”入口，但不会出现桌面文档应用里的编辑、发布、回收站或版本历史动作
- 复制结果：点击分享入口后，会复制当前公开文档的 canonical 公共链接，而不是桌面窗口路由、内部 API 地址或兼容重写前的旧地址；若详情由兼容路径或非 canonical slug 打开，当前也会先收口后再复制
- 反馈提示：复制成功与失败时，都有轻量反馈文案；失败不会打断当前阅读
- 搜索回跳：从 `/docs/search` 进入详情后执行复制，再返回，仍会回到原搜索结果，不会因为分享动作丢失浏览上下文
- 范围边界：首批当前只提供复制公开链接，不开放海报生成、社交卡片编辑、分享统计或其他治理能力

### 1. 日常提交前

优先运行：

```bash
npm run setup:hooks
npm run validate:baseline:quick
```

适用场景：

- 前端页面、共享组件、Console 权限链路调整
- 纯文档之外、但又不需要完整后端回归的日常提交前检查
- 开发中的中间态小提交、本地保存点、连续修正批次

补充说明：

- `setup:hooks` 只需首次执行一次；之后提交时会自动运行：
  - `check:repo-hygiene:staged`
  - `lint:staged`
  - Conventional Commits 提交标题校验
- 如果只想看“本次准备提交的内容”是否会命中身份语义专题，可先运行：

```bash
npm run check:identity-impact:staged
```

- 如果提交被 hooks 拦截，优先先修正本次变更，不要绕过 hooks 强行提交

### 2. 合并前 / 跨层改动后

推荐运行：

```bash
npm run validate:baseline
```

适用场景：

- 涉及后端 Service / Repository / API 契约
- 涉及前后端联动字段、权限或路由
- 需要给出最小“本地可构建、可测试”结论时
- 准备发起 `PR -> master`，需要对这一批改动形成合并判断时

如果准备发起到 `master` 的 PR，再补一轮：

```bash
npm run lint:changed
npm run check:repo-hygiene
```

如果想在本地先复现当前 `Repo Quality` 的最小门禁，也可直接运行：

```bash
npm run validate:ci
```

如果需要把本轮 `Repo Quality` 本地复现结果直接回写到 PR 或批次级回归记录，可执行：

```bash
npm run validate:ci -- --report
```

如果希望报告直接落盘，可执行：

```bash
npm run validate:ci -- --report-file .tmp/validate-ci-report.md
```

如需把当前批次已生成的自动化报告进一步收成一份变更回归记录，可执行：

```bash
npm run collect:change-regression-record -- --title "当前批次" --scope "当前 PR / 改动批次"
```

如果本轮还要一并带上 baseline 或 `M14` 记录，请显式传入对应报告路径，例如：

```bash
npm run collect:change-regression-record -- --title "当前批次" --scope "当前 PR / 改动批次" --baseline-report .tmp/baseline-report.md --host-record .tmp/m14-host-maintenance-record.md
```

说明：

- `master` 当前受规则保护，只允许通过 PR 合并
- 批次级回归记录默认放在这一层补，不要求绑定每一个本地 commit
- GitHub Actions 中的 `Repo Hygiene` 使用全仓预算扫描并追加全量文档治理，`Frontend Lint` 使用四个 Web workspace 全量零 warning lint；本地 `validate:ci` 使用 changed-only 文本卫生并同样追加全量文档治理，兼顾 PR 稳定性与治理口径一致
- `Native Images` 是 CI-only 组件，覆盖多平台原生产物和 Linux 双架构 API 镜像自检
- `Backend Guard` 当前按变更文件触发：先用 `check:backend-impact` 判定是否命中后端 / API 影响面，再决定是否执行 `validate:backend`
- `Identity Guard` 当前也已改为按变更文件触发：先用 `check:identity-impact` 判定是否命中身份语义影响面，再决定是否执行 `validate:identity`
- 当前 changed-only 入口与 `Repo Quality` 的 Backend / Identity impact 变更文件收集逻辑已统一复用 `Scripts/collect-changed-files.mjs`
- `check:repo-hygiene:changed` 与 `check:repo-hygiene:staged` 当前也已切到统一 collector，不再单独维护 `git diff` 口径
- `check:repo-quality-contract` 当前会校验 workflow 六个组件、聚合 `Candidate Quality`、ruleset、本地 `validate:ci` 与 CI-only 组件契约，避免门禁名称或执行面无声漂移
- `check:identity-impact` 的命中范围当前已收口到单一规则源，只覆盖身份语义代码、Auth 协议输出、前端 Token 解析、`AuthFlow`、身份专题文档与实际身份门禁资产；通用规划、PR 模板和 ruleset 变更不会机械触发完整身份回归
- `check:backend-impact` 的命中范围当前覆盖后端宿主、服务、模型、仓储、DbMigrate、后端测试、后端配置和后端门禁资产
- 工作区级 changed-only 默认使用 `collect:changed`，同时合并 staged、unstaged 与未跟踪文件，并排除符合 `.gitignore` 的本地内容
- 提交前只看 staged 内容时，优先使用 `collect:changed:staged`、`lint:staged`、`check:backend-impact:staged` 与 `check:identity-impact:staged`
- `check:repo-hygiene` 本地全量扫描仍建议按需人工执行，适合做历史清理批次时使用

### 3. 身份语义相关改动后

再追加：

```bash
npm run validate:identity
```

适用场景：

- `CurrentUser` / `IHttpContextUser` / `UserClaimReader` / `ClaimsPrincipalNormalizer`
- `UserClaimTypes`、角色 / Scope / 授权策略常量
- `Radish.Auth` 的 `AccountController`、`AuthorizationController`、`UserInfoController`
- 前端 Token 解析、OIDC 回调、`userinfo` 契约说明

补充说明：

- `validate:identity` 是身份语义专题入口，不替代 `validate:baseline`
- 若本轮触达 Auth 输出、`userinfo`、官方客户端 Token 解析或 `Radish.Api.AuthFlow.http`，再按 [身份语义防回归回归手册](/guide/identity-claim-regression-playbook) 补 `AuthFlow` 与官方顺序回归

### 4. 宿主或配置相关改动后

再追加：

```bash
npm run validate:baseline:host
```

适用场景：

- `DbMigrate`
- 连接定义、种子前置状态
- 宿主配置与最小部署自检链路

补充说明：

- 当前默认先从 [M14 宿主运行首轮执行清单](/records/m14-host-runtime-checklist) 开始，按 `validate:baseline:host -> doctor/verify -> 健康检查/日志 -> 网关与部署链路` 的顺序排障
- 当前主路径已经明确收束为：启动前先跑 `npm run validate:baseline:host`，宿主启动后再跑 `npm run check:host-runtime`
- 不要跳过 `doctor` / `verify` 直接把问题归因到宿主代码或外层反代
- 如果需要把启动前这轮验证直接回写到维护记录、回归记录或 PR，可执行：

```bash
npm run validate:baseline:host -- --report
```

- 如果希望直接把启动前验证报告落盘，可执行：

```bash
npm run validate:baseline:host -- --report-file .tmp/baseline-host-report.md
```

- 如果宿主已经启动，再补一轮：

```bash
npm run check:host-runtime
```

- 这一轮通过后，再继续看更上层的 Gateway / 反代 / OIDC 问题
- 如果需要继续判断 `console` 等扩展下游状态，再直接查看 `https://localhost:5000/healthz`
- 如果默认检查失败，且希望脚本顺手把失败宿主的 `/healthz` 摘要一起打出来，可追加：

```bash
npm run check:host-runtime -- --details
```

- 如果你需要把这轮运行态结论直接回写到维护记录、回归记录或 PR，可追加：

```bash
npm run check:host-runtime -- --report
```

- 如果你希望脚本直接把报告写到文件，而不是从终端复制，可追加：

```bash
npm run check:host-runtime -- --report-file .tmp/host-runtime-report.md
```

- 如果两段报告都已生成，想把它们直接汇总成一份 `M14` 维护记录，可执行：

```bash
npm run collect:m14-host-record
```

- 默认会读取 `.tmp/baseline-host-report.md` 与 `.tmp/host-runtime-report.md`，并输出 `.tmp/m14-host-maintenance-record.md`

- 如果既要终端分诊，又要固定格式回写，可直接组合：

```bash
npm run check:host-runtime -- --details --report
```

- 如果既要终端分诊，又要把固定格式报告直接落盘，可直接组合：

```bash
npm run check:host-runtime -- --details --report-file .tmp/host-runtime-report.md
```

## 当前仍保留为专题回归的资产

以下内容当前不并入默认自动化脚本，而继续保持专题使用：

- `Radish.Api.Tests/HttpTest/*.http`
- 各专题文档中的最小人工验收顺序
- 上传配额 `Cache=Redis / Valkey` 集成测试：必须显式启用 `RADISH_TEST_UPLOAD_QUOTA_INTEGRATION=1`，并提供限定本机端口、database 15 和本轮前缀；缺连接或连接失败必须失败。普通无启用入口显式跳过，不能计为运行验收；[命令与范围](../features/upload-quota-boundary-fix-plan.md#6-已实现测试入口)单独维护。
- `npm run check:public-head-smoke`：部署后公开详情 head 注入、robots 与动态 sitemap smoke
- 需要先启动本地服务的联调链路

专题选择建议见：[专题回归索引](/guide/regression-index)

原因很简单：这些资产依赖运行中的宿主、账号、Token 或人工观察结果，当前阶段更适合作为“专题回归层”，而不是默认本地自动化层。

## 失败时先看哪里

如果你现在面对的是 `Repo Quality`、`validate:ci`、`check:repo-quality-contract`、身份语义条件触发或受限环境边界提示，优先先看：[Repo Quality 故障分诊手册](/guide/repo-quality-troubleshooting)。

- 前端类型错误：优先看对应 workspace 的 `tsc` 输出
- Web workspace node 测试失败：按失败步骤查看对应 workspace 的 `tests/`，不把 quick 模式理解为只执行 Client 测试
- 权限扫描失败：优先看 `Scripts/check-console-permissions.mjs` 输出中的四层对齐差异
- 身份语义扫描失败：优先看 `Scripts/check-identity-claims.mjs` 输出中的命中位置，确认是否回退到原始 Claim 解析或直接字符串判断
- 若命中 `AccountController / AuthorizationController / UserInfoController`：优先按 Phase 4 口径确认是否误恢复了历史输出承诺，而不是直接放宽白名单
- 后端构建 / 测试失败：优先看验证入口打印出的 `dotnet` 命令输出；Windows 默认经 `Scripts/dotnet-local.ps1` 包装，macOS / Linux 默认直接执行 `dotnet`
- `doctor` / `verify` 失败：优先核对当前环境配置、`MainDb` / `Databases` 与关键 `ConnId`
- 如果是 Wiki / 文档链路，额外确认 `doctor` 是否已报告 `WikiDocument.Visibility`、`AllowedRoles`、`AllowedPermissions` 等缺列；旧 SQLite 库需要重新执行 `DbMigrate apply` 触发自动补齐
- `check:repo-quality-contract` 失败：优先回到 workflow / ruleset / 本地 `validate:ci` contract，而不是先改业务代码
- `validate:ci` 失败：优先拆成 `Repo Hygiene changed-only`、`Frontend Lint changed-only`、`Baseline Quick`、条件 `validate:backend`、条件 `validate:identity` 五类
- 若需要把本轮判断回写到 PR 或维护记录，优先直接复用 `check:backend-impact / check:identity-impact` 的命中原因类别，以及 `Repo Quality 故障分诊手册` 的失败归类

## 边界说明

- 当前已接入最小 CI 门禁，但仍以“变更文件优先”为主
- 当前不默认承诺 `HttpTest` 已自动化
- 当前不默认承诺前端具备完整 Vitest / RTL / Playwright 基线
- 当前只是在已有资产之上补“统一入口”和“分层说明”

## Windows 本机宿主占用说明

在 Windows 本机联调时，如果 `Radish.Api`、`Radish.Auth`、`JetBrains.Debugger.Worker` 等进程仍在占用默认 `bin\Debug` 输出目录，`dotnet build` 或 `dotnet test` 可能因为 DLL 被锁而失败。

处理顺序建议如下：

1. 优先停止本机运行中的宿主或调试进程，再执行默认的构建与测试验证。
2. 如果这轮只是做必要的编译 / 测试确认，且暂时不方便停宿主，可改用隔离输出目录完成验证，避免覆盖正在运行的宿主产物。
3. 自动化验证与真实联调尽量拆开执行，不要长时间共用同一个默认输出目录反复覆盖。

## Flutter 构建前字体准备

在干净签出中，先进入 `Clients/radish.flutter` 并运行 `node tool/prepare-serif-font.mjs`，再执行 Flutter 测试或构建。已有字体缓存可用 `--verify` 离线复查。[固定版本与离线导入](../../Clients/radish.flutter/assets/fonts/noto/README.md)

## Flutter Android 平台测试 JDK 说明

`Clients/radish.flutter` 的 Dart 层回归继续使用：

```bash
flutter test
```

实例连接改动可在 `Clients/radish.flutter` 使用已有依赖定向回归。下列用例覆盖服务器选择、回调与实例绑定、最近访问、旧通知格式和平台存储。通知替身含历史导航字段，仍需单独核对真实生产者的响应。

```bash
flutter test --no-pub test/native_instance_discovery_test.dart test/instance_auth_test.dart \
  test/instance_follow_ups_test.dart test/notification_repository_test.dart \
  test/platform_persistence_test.dart test/platform_services_test.dart
```

Android JVM 单测覆盖原生 OIDC 回调解析、待取队列和外部 ID 字符串化。无实例归属的外部论坛自动跳转已停用。使用 Android Studio 自带 JBR，在 macOS 的 `Clients/radish.flutter/android` 目录运行 `./gradlew :app:testDebugUnitTest`。Windows 本机执行这类测试时，不要使用系统默认 `java`。如果默认 JDK 是 `25.x`，当前 Gradle / Kotlin DSL 可能会在脚本解析阶段失败。

Windows 下先把 `JAVA_HOME` 指向 Android Studio 自带 JBR，再运行 Gradle。

```powershell
cd Clients/radish.flutter/android
$env:JAVA_HOME='D:\Program Files\JetBrains\Android Studio\jbr'
.\gradlew.bat :app:testDebugUnitTest
```

如果 Android Studio 安装路径不同，使用对应安装目录下的 `jbr`。不要为了这条测试链路改用 Oracle / 系统默认 JDK，也不要把该失败误判为 Flutter handoff 或 OIDC 业务代码回归。

## Flutter iOS 原生构建说明

修改 `Clients/radish.flutter` 下 iOS 壳层、OIDC callback、安全存储、entitlements 或插件接线后，除 Dart 测试与 `flutter analyze` 外，至少执行无签名 Simulator build 与 RunnerTests build-for-testing：

```bash
cd Clients/radish.flutter
node tool/prepare-serif-font.mjs
flutter build ios --simulator --debug --no-codesign

cd ios
xcodebuild build-for-testing -quiet \
  -project Runner.xcodeproj \
  -scheme Runner \
  -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO
```

该门禁只验证 iOS 编译、Flutter plugin、Swift / Objective-C 与原生测试接线，不会启动 Gateway / Auth / API 或 Simulator，也不能替代 phone / tablet 真实运行验收。iOS 本地开发证书必须由运行命令显式 opt-in；Apple Team、签名、provisioning、真机和分发继续属于独立后置门禁，不提交到仓库。

## Flutter Android 人工验收分层

截至 `2026-05-04`，Flutter Android MVP 第一轮 RC 已完成并给出 Go 结论。后续若改动 `Clients/radish.flutter` 下 Android 壳层、`discover / forum / docs / profile` 原生页面、handoff、Android Back、OIDC 回调、本地复访状态、签名配置或 release 构建脚本，仍应按本节补对应开发阶段或 release 前验证。当前人工验收优先覆盖已经具备真实入口、真实数据或可稳定手工触发的链路：登录、退出、会话恢复、`discover / forum / docs / profile` 真实读取、forum feed、forum detail、评论阅读、评论分页、评论发布 / 回复、纯文本发帖与失败草稿保留、detail 原地登录续接、docs 搜索 / 内链、公开商城列表与商品详情、登录态单商品购买、订单 / 背包 / 钱包回流、公开详情链接复制、profile 复访、最近访问公开路由、轻回应发布，以及已登录壳层的通知列表回流和单条已读。

**通知回流。** [双 AVD 实测](../records/f4-flutter-native-android-dual-instance-2026-12-17.md)已验证列表和单条已读，真实 `PostCommented` 在旧列表中缺少目标，详情跳转尚未通过。复验时用另一账号创建真实评论，再从接收账号的站内通知进入本站帖子。携带评论 ID 时核对定位，返回时核对来源 tab。两站使用相同内部编号时还要核对帖子公开 ID 与已读归属。不可用目标保持只读。[回流方案](../features/notification-center-deepening.md#flutter-forum-target)

单条已读成功后局部更新，失败保留原状态并提示。打开可跳转的未读论坛通知时也会尝试标记已读，失败不阻断详情打开。系统推送、完整通知中心、批量已读、删除通知和通知设置仍在 Android MVP 范围外。

**帖子详情登录回流。** 游客从轻回应区、评论区或发帖入口登录后，应分别回到对应区域或输入表单。轻回应发布只刷新回应墙和成功提示，发布根评论或回复只局部更新评论区。具体步骤见 [Flutter README](../../Clients/radish.flutter/README.md)。

Android MVP 本地 release APK 发布候选当前已完成首轮收口。涉及 Android 包身份、release signing、main manifest 权限、Gateway 基址或 RC 构建脚本时，除 Dart / Android 平台自动化外，还应确认：

- `flutter build apk --release` 可产出 APK
- release 包包含 main manifest 的 `INTERNET` 权限
- Android 包身份保持 `com.radish.client`，应用显示名保持 `Radish`
- 未配置正式签名时仍可回落到 debug signing 完成本地 RC 构建验证
- 若准备外部分发，`.\gradlew.bat :app:checkReleaseSigningConfig` 应通过；该检查只验证签名材料前置，不提交真实密钥
- 真实 `android/key.properties`、`.jks` 与 `.keystore` 不进入版本库
- 真机使用 `localhost` 访问本机 Gateway 时，按实际端口设置 ADB 反向转发，检查基础读取与关键样式。登录另需启用[原生发现](./configuration.md#native-discovery)，确认 Flutter 与系统浏览器均信任站点

**双实例验收。** 用[候选核验脚本](../../Clients/radish.flutter/tool/check-android-candidate.mjs)核对指定 APK 的签名、构建站点标记和 SHA-256，按[实测记录](../records/f4-flutter-native-android-dual-instance-2026-12-17.md)回读两台设备的安装摘要。分别验证登录与退出、A → B → A、同编号内容、草稿处理、进程重建和单站故障恢复。单独加载临时 CA 的专用包须单列摘要和结果，原包仍需独立通过证书校验与业务流程。

## Tauri 正式弃用资产验证边界

Tauri 已正式弃用，不进入开发、UI、候选 CI 必需矩阵、构建、签名、分发或验收门禁，也不再绑定 WebOS。历史 Tauri + WebOS 桌面壳验证只作为验证资产保留，不构成重启条件；长期桌面安装包由 Flutter Native 在共享 UI 与平台门禁后承接。`/desktop` 仅作为 WebOS 保留入口，`/docs` 只作为公开内容壳层和早期 spike 样例。

Tauri 历史目录和专属桥接默认不再修改。若因安全或仓库卫生需要明确维护历史资产，验证范围由该任务单独裁决；既有 `radish.client` type-check / test / build、`cargo build`、release 与 installer 命令只作历史参考，不恢复为日常或候选门禁。单纯修改纯 Web、Flutter 或 WebOS `/desktop` 不要求追加 Tauri 构建。

历史 Tauri + WebOS 验证已通过 GUI 启动、WebOS 桌面布局、窗口生命周期观察、系统浏览器登录 / 登出 loopback 回跳、Windows NSIS installer 构建、安装、启动、卸载与覆盖安装人工验收；release 命令行窗口问题也已修复。候选身份、安装权限差异、SmartScreen、签名、自动更新、托盘、菜单、协议注册和正式分发体积等细节只作为历史验证事实保留，不把历史结果当作现行发布结论。

## 受限环境说明

在某些受限沙盒中，顶层 shell 可以执行 `npm run ...`，但 Node 脚本内部再次拉起 `node / npm / dotnet / powershell` 子进程可能被系统直接拒绝。

当前仓库脚本已经尽量减少对 `cmd.exe /c` 的依赖，并统一走共享执行层；验证入口按平台分流：Windows 使用 PowerShell 包装脚本，macOS / Linux 直接执行 `dotnet`。如果仍看到“当前受限环境禁止从 Node 脚本再拉起外部进程”这类提示，说明问题不在业务脚本逻辑，而在当前运行环境的子进程边界。

这种情况下，优先做法是：

1. 直接在外层 shell 执行目标入口，例如 `npm run validate:ci`
2. 或在允许子进程的本机 / 提权环境中执行同一命令

不要把这类失败误判为 `Repo Quality`、`Identity Guard` 或 changed-only 规则本身回归。

## 二进制资产门禁

本仓采用 [Radish 系列资产规则 v1](https://github.com/RadishIntelligence/.github/tree/main/asset-policy/v1)。单个二进制超过 5 MiB 时须登记例外，新增二进制合计超过 10 MiB 时提示复核。本仓的输出路径和例外以 [policy.tsv](../../.radish-assets/policy.tsv) 为准。

新克隆在仓库根目录运行 `git config --local core.hooksPath .githooks` 启用本地钩子。PR 检查会核对新增提交中的资产。可用 `bash .radish-assets/check.sh --staged` 检查暂存区。
