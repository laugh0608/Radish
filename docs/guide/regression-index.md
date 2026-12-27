---
maintenance: living
---

# 专题回归索引

> 本页用于回答两个问题：
>
> 1. 改了某个模块后，除了 `validate:baseline` 之外还该跑哪些专题回归？
> 2. 规范化后的 `HttpTest` 脚本名分别对应哪个主题？

## 使用顺序

建议按以下顺序执行：

1. 先跑自动化基线：
   - 日常改动先跑 `npm run validate:baseline:quick`
   - 跨层改动再跑 `npm run validate:baseline`
   - 宿主 / 配置 / `DbMigrate` 相关改动再跑 `npm run validate:baseline:host`
   - 若需要在本地复现当前 `Repo Quality` 最小门禁，再跑 `npm run validate:ci`
   - 若当前处于首版 `dev` 收官或准备判断“可发内部开发版”，优先同时查看 [首版 dev 总回归与发布前检查单](/records/dev-first-regression-checklist)
   - 若自动化失败点集中在 `Repo Quality`、`validate:ci`、contract 自校验或受限环境边界，优先看 [Repo Quality 故障分诊手册](/guide/repo-quality-troubleshooting)
2. 再按改动主题补专题回归：
   - 需要账号、Token、运行中宿主的，优先看本页对应 `HttpTest`
   - 需要人工观察 UI、窗口跳转、深链或实时行为的，再补专题文档中的人工验收顺序
   - 当前已统一模板的样板专题见：[人工验收模板](/records/manual-acceptance-template)
   - 若本轮是首轮收口或补丁复验，建议再补一条 [回归结论记录模板](/records/regression-result-template) 对应的结果记录
   - 若需要给周志、PR 或评审补一页完整记录，优先按 [变更回归记录模板](/records/change-regression-record-template) 整理
   - 当前公开壳层的批次级记录样例见：[公开壳层首轮收口与真实联调复核变更回归记录（2026-04-16）](/records/public-shell-change-regression-record-2026-04-16)
   - 当前 Flutter Android MVP 的批次级记录样例见：[Flutter Android MVP 第七批首个主链路变更回归记录（2026-05-01）](/records/flutter-android-mvp-regression-record-2026-05-01)、[Flutter Android MVP profile 最近文档轻量多条列表变更回归记录（2026-05-01）](/records/flutter-android-mvp-profile-recent-docs-record-2026-05-01)、[Flutter Android MVP docs 详情只读上下文补强记录（2026-05-01）](/records/flutter-android-mvp-docs-detail-readonly-context-record-2026-05-01)、[Flutter Android MVP forum detail 来源上下文与错误态补强记录（2026-05-01）](/records/flutter-android-mvp-forum-detail-readonly-context-record-2026-05-01)、[Flutter Android MVP profile 空态人称与文档口径复核记录（2026-05-02）](/records/flutter-android-mvp-profile-empty-copy-record-2026-05-02) 与 [Flutter Android MVP profile 公开主页长文本窄屏显示复核记录（2026-05-02）](/records/flutter-android-mvp-profile-long-text-record-2026-05-02)；准备内测分发时优先补看 [Flutter Android MVP 内测分发前置整理记录（2026-05-01）](/records/flutter-android-internal-rc-prep-record-2026-05-01)、[Flutter Android MVP RC 补验评估记录（2026-05-02）](/records/flutter-android-mvp-rc-supplemental-assessment-2026-05-02)、[Flutter Android MVP 第八至第二十批验证索引（2026-05-02）](/records/flutter-android-mvp-validation-index-2026-05-02) 与 [Flutter Android MVP RC 验收记录（2026-05-04）](/records/flutter-android-mvp-rc-acceptance-record-2026-05-04)，使用正式域名临时 smoke 时可参考 [Flutter Android MVP 正式域名临时 smoke 记录（2026-05-02）](/records/flutter-android-mvp-radishx-smoke-record-2026-05-02)
   - React 复用路线历史结论、Capacitor Android 已清理代码的 spike 记录或 Tauri 历史验证相关问题，优先参考 [React 复用路线 Capacitor / Tauri Spike 记录（2026-05-04）](/records/react-capacitor-tauri-spike-record-2026-05-04)、[Tauri + WebOS 桌面安装包第二轮分发评估清单（2026-05-05）](/records/tauri-webos-desktop-distribution-evaluation-2026-05-05) 与 [多端客户端路线评估方案](/planning/multiplatform-client-route-evaluation)；当前 Tauri 正式弃用且不再绑定 WebOS
   - 若本轮涉及 `Backend Guard / Identity Guard` 或 `validate:ci` 分流，记录时默认补清“后端 / 身份语义命中原因”和“失败归类 / 受限环境边界”

## 按改动主题选择回归

| 改动主题 | 什么时候补跑 | `HttpTest` / 脚本入口 | 专题文档 / 人工验收入口 | 说明 |
| --- | --- | --- | --- | --- |
| forum 公开移动入口 / 公开内容壳层 | `/forum`、`/forum/category/:categoryId`、`/forum/search`、`/forum/post/:postId` 的公开壳层路由、搜索过滤、列表卡片、分类上下文、详情阅读节奏、返回链路、分页状态改动后 | `npm run type-check --workspace=radish.client`、`npm run build --workspace=radish.client` | [forum 公开移动入口人工验收清单](/records/forum-public-mobile-acceptance)、[前端多壳层策略](/frontend/shell-strategy) | 当前以前端 UI / 路由人工验收为主；若同时触达论坛读取接口，再并行补 `Forum.Core / Forum.Comment` |
| docs 公开阅读 / 公开搜索 / 公开分享首批 / 公开内容壳层 | `/docs`、`/docs/search`、`/docs/:slug` 的公开壳层路由、关键词搜索、分页、目录/搜索回跳、复制公开链接、正文阅读或文档内链跳转改动后 | `npm run type-check --workspace=radish.client`、`npm run build --workspace=radish.client` | [docs 公开阅读首批人工验收清单](/records/docs-public-acceptance)、[文档系统](/guide/document-system)、[前端多壳层策略](/frontend/shell-strategy) | 当前以公开壳层 UI / 路由人工验收为主；公开 `/docs` 不承接编辑、发布、回收站、版本回滚和权限治理。若同时触达 Wiki 读取接口，再并行补 `Radish.Api.Wiki.http` |
| docs 正式 Web Author 协作 | `/docs/mine`、`/docs/compose`、`/docs/edit/:id`、`/docs/revisions/:id` 的 Owner / Invitee / Editor、共享草稿、邀请响应、CAS 保存、提交 / 撤回、冲突恢复或正式版本回看改动后 | `npm run test --workspace=@radish/http`、`npm run test --workspace=radish.client`、client type-check / build；涉及后端契约时补 `WikiAuthoringControllerTest / WikiAuthoringServiceTest / WikiAuthoringRepositoryTest` | [作者协作使用说明](/guide/docs-author-collaboration)、[权威设计](/features/wiki-author-contribution-collaboration-design) | Author 入口只承接创作、协作、保存和提交；审核、发布及其他治理动作归 Console，公开 `/docs` 保持只读 |
| Wiki 附件隐私与生命周期 | `WikiAttachmentReference`、Wiki 私有默认、正文 / 草稿 / revision 引用、动态 ACL、访问令牌、清理或历史回填改动后 | Main migration doctor / apply / verify、SQLite / PostgreSQL migration / Repository / Service / 并发测试、`Radish.Api.Attachment.*.http`、`Radish.Api.Wiki.http`、`@radish/http` 与 client 定向测试 | [Wiki 附件隐私与生命周期权威闭环](/features/wiki-attachment-privacy-lifecycle-design)、[文件上传设计](/features/file-upload-design) | `Attachment.IsPublic` 不是 Wiki 可见性真相；通用 Document 不属于 Wiki 产品域，令牌必须先做当前 Wiki ACL 再消费，清理必须覆盖正文、草稿和 revision 权威引用 |
| 公开发现与问答 | 发现流、续页、待解决优先排序或返回来源改动 | `discoverFeed.test.ts`、`publicRouteState.test.ts`、`publicRouteNavigation.test.ts`、`ForumQuestionRepositoryTest` | [公开导航](public-navigation-regression.md#公开社区分发页)、[问答入口](../features/discover-public-app.md#discover-pending-questions) | 分开核对发现页游标和问答页的 `sort / page` |
| 个人公开页与互动 | 公开资料、页签、分享、登录状态、关注、屏蔽或发起私聊改动 | `npm run type-check --workspace=radish.client`、`npm run build --workspace=radish.client`、`profileRelationship.test.ts`、`userInteractionSync.test.ts` | [公开资料](../records/profile-public-acceptance.md)、[双账号复验](public-navigation-regression.md#profile-denial-check) | 核对拒绝和通知先后、旧响应与普通错误重试。资料读取另看 `Radish.Api.User.Profile.http` |
| 公开榜单首批 / 公开内容壳层 | `/leaderboard`、`/leaderboard/:type` 的公开壳层路由、榜单切换、分页、“我的排名”显示或用户榜单跳转改动后 | `npm run type-check --workspace=radish.client`、`npm run build --workspace=radish.client` | [公开榜单首批人工验收清单](/records/leaderboard-public-acceptance)、[前端多壳层策略](/frontend/shell-strategy) | 当前以公开壳层 UI / 路由人工验收为主；若同时触达排行榜接口或桌面排行榜，再并行补 `Leaderboard / Experience` |
| 公开商城浏览 / 正式 Web 交易回流 | `/shop`、`/shop/products`、`/shop/product/:productId`、`intent=purchase`、`/shop/orders`、`/shop/order/:orderId`、`/shop/inventory` 的公开浏览、登录回流、订单或背包路径改动后 | `npm run type-check --workspace=radish.client`、`npm run build --workspace=radish.client`，涉及 route state / 登录回流时补对应 Node 契约测试 | [公开商城浏览首批人工验收清单](/records/shop-public-acceptance)、[商城正式 Web 回流与 WebOS 深链保留](/guide/shop-web-return-paths)、[前端多壳层策略](/frontend/shell-strategy) | 公开 canonical 仍只用 `/shop/product/:productId`；购买 intent、订单和背包属于登录态私域路径。若同时触达 WebOS 商城窗口，再并行补 WebOS 历史深链回归 |
| Flutter 通知与实例连接 | 通知目标、分组已读、窄屏面板、站点验证或断站提示改动 | [Flutter 定向测试与设备验收](flutter-platform-validation.md#flutter-android-平台测试-jdk-说明) | [评论回流](../features/notification-center-deepening.md#flutter-forum-target)、[实例发现失败](../frontend/client-server-connection-plan.md#discovery-failures) | 分开登记共享层、离屏检查、默认入口与临时 CA 专用包，设备记录绑定安装包摘要 |
| Flutter Android MVP / 条件维护壳层 | `Clients/radish.flutter` 下 Android 壳层、docs / forum / discover / profile 原生页面、handoff、Android Back、OIDC 回调或本地复访状态改动后 | `flutter test test/<topic>_test.dart`、`flutter test test/smoke_test.dart`、`flutter analyze`、必要时补 `.\gradlew.bat :app:testDebugUnitTest` | [Flutter Android RC 分发前置清单](/records/flutter-android-rc-distribution)、[Flutter Android MVP 第七批首个主链路变更回归记录（2026-05-01）](/records/flutter-android-mvp-regression-record-2026-05-01)、[Flutter Android MVP docs 详情只读上下文补强记录（2026-05-01）](/records/flutter-android-mvp-docs-detail-readonly-context-record-2026-05-01)、[Flutter Android MVP forum detail 来源上下文与错误态补强记录（2026-05-01）](/records/flutter-android-mvp-forum-detail-readonly-context-record-2026-05-01)、[Flutter Android MVP profile 空态人称与文档口径复核记录（2026-05-02）](/records/flutter-android-mvp-profile-empty-copy-record-2026-05-02)、[Flutter Android MVP profile 公开主页长文本窄屏显示复核记录（2026-05-02）](/records/flutter-android-mvp-profile-long-text-record-2026-05-02)、[Flutter Android MVP 内测分发前置整理记录（2026-05-01）](/records/flutter-android-internal-rc-prep-record-2026-05-01)、[Flutter Android MVP RC 补验评估记录（2026-05-02）](/records/flutter-android-mvp-rc-supplemental-assessment-2026-05-02)、[Flutter Android MVP 第八至第二十批验证索引（2026-05-02）](/records/flutter-android-mvp-validation-index-2026-05-02)、[Flutter Android MVP 正式域名临时 smoke 记录（2026-05-02）](/records/flutter-android-mvp-radishx-smoke-record-2026-05-02)、[Flutter Android MVP RC 验收记录（2026-05-04）](/records/flutter-android-mvp-rc-acceptance-record-2026-05-04)、`Clients/radish.flutter/README.md` | 只有实际修改 Flutter 或触发其阻断、安全、认证兼容维护时才跑本行验证；纯 Web 改动不要求 Flutter 跟跑。涉及 Android 原生 handoff、OIDC callback、签名或 release 构建时再补 Gradle 单测、签名检查与 release APK 真机复核 |
| Tauri 正式弃用资产 | 已归档至 `../HistoricalAssets/Radish/radish-tauri/` 的 Tauri 配置、`tauriBridge` 或历史验证资料因安全 / 卫生任务被明确维护后 | 验证范围由该维护任务单独裁决；历史参考为 `radish.client` type-check / test / build 与 `cargo build` | [React 复用路线 Capacitor / Tauri Spike 记录（2026-05-04）](/records/react-capacitor-tauri-spike-record-2026-05-04)、[Tauri + WebOS 桌面安装包第二轮分发评估清单（2026-05-05）](/records/tauri-webos-desktop-distribution-evaluation-2026-05-05)、[多端客户端路线评估方案](/planning/multiplatform-client-route-evaluation)、[前端多壳层策略](/frontend/shell-strategy)、`../HistoricalAssets/Radish/radish-tauri/README.md` | Tauri 不进入当前开发、UI、CI、构建、发布或验收门禁；历史验证事实保留，不构成重启条件 |
| 身份语义 / Claim / Auth 协议输出 | `CurrentUser`、Claim 常量、Auth 输出、`userinfo`、Token 解析、协议消费者改动后 | `npm run validate:identity`、`npm run check:identity-claims`、`Radish.Api.AuthFlow.http` | [身份语义防回归回归手册](/guide/identity-claim-regression-playbook)、[身份语义 Phase 4 实施与回滚窗口](/guide/identity-claim-phase4-rollout-window) | 默认先跑 `validate:baseline + validate:identity`；若触达协议输出或官方消费者，再补 `AuthFlow` 与官方顺序回归 |
| 认证 / OIDC / 基础烟雾 | 登录、Token、网关入口、基础连通性改动后 | `Radish.Api.AuthFlow.http`、`Radish.Api.Smoke.http`、`Radish.Api.Tenant.http` | [验证基线说明](/guide/validation-baseline) | 所有需要 Bearer Token 的专题都默认先从 `AuthFlow` 取 token；若本轮涉及身份语义 / Claim 口径，同时优先补 `check:identity-claims` 与 `AuthFlow` 回归 |
| 社区关系链 / 内容治理 / 分发流 | 关注、屏蔽、圈子分页、举报审核或登录态分发改动 | `Radish.Api.Community.http`、`Radish.Api.UserBlock.http`、`UserFollowFeedVisibilityTest`、`circleData.test.ts`、`circlePresentation.test.ts` | [圈子](../features/circle.md#circle-page-recovery)、[分发资格](../features/forum-features.md#feed-visibility)、[社区主线](../features/community-m12-p0-acceptance.md) | 按总数区分越界和单页不可见。分别验证禁用帖与屏蔽作者不会占用候选名额 |
| 论坛核心主链 / 分类标签 / 帖子版本恢复 | 分类、标签、发帖、帖子列表 / 详情、帖子编辑、Revision / CAS、旧历史兼容或恢复改动后 | `Radish.Api.Forum.Core.http`，涉及服务端版本契约时补 Main migration doctor / apply / verify、Repository / Service / Controller / 并发测试 | [论坛应用功能说明](/features/forum-features)、[论坛内容版本完整性与作者恢复](/features/forum-content-version-recovery-design)、[论坛编辑历史（兼容）](/features/forum-edit-history) | 新版本真相只认完整 Revision；旧 EditHistory 不得作为可恢复快照，恢复必须创建新版本并通过 CAS |
| 论坛评论 / 回复 / 评论版本恢复 | 评论树、回复、评论编辑、Revision / CAS、评论时间窗、旧历史兼容或恢复改动后 | `Radish.Api.Forum.Comment.http`，涉及服务端版本契约时补 Main migration doctor / apply / verify、Repository / Service / Controller / 并发测试 | [论坛内容版本完整性与作者恢复](/features/forum-content-version-recovery-design)、[论坛编辑历史（兼容）](/features/forum-edit-history)、[`GetCommentTree` 兼容入口退场清单](/records/comment-tree-compat-retirement-checklist) | 根评论与子评论共用版本契约；普通作者仍受时间窗和编辑次数约束，旧 EditHistory 只保留受权兼容证据 |
| 论坛投票 | 投票模型、发帖附带投票、状态筛选、票数 / 截止排序、投票提交、结束投票改动后 | `Radish.Api.Forum.Poll.http` | [论坛投票 MVP 设计方案](/features/forum-poll-mvp) | 当前脚本已覆盖投票视图、状态筛选、票数 / 截止排序、重复投票拦截与结束投票；涉及欢迎 App 交互时再补专题文档中的人工验收 |
| 论坛问答 | 问答帖发布、回答提交、采纳、问答视图 / 排序改动后 | `Radish.Api.Forum.Question.http` | [论坛问答 MVP 设计方案](/features/forum-qa-mvp) | `P4-ext` 首轮回归继续复用该脚本 |
| 论坛抽奖 / 浏览记录 | 抽奖参与、开奖、中奖通知、浏览记录写入 / 回看改动后 | `Radish.Api.Forum.Lottery.http`、`Radish.Api.User.Profile.http` | [论坛抽奖 MVP 设计方案](/features/forum-lottery-mvp) | 当前最完整的“脚本 + 人工验收顺序”样例 |
| 聊天室 REST 主链 | 频道列表、历史分页、发送、撤回、在线成员、未读同步改动后 | `Radish.Api.Chat.http` | [聊天室 App 文档总览](/features/chat-app-index)、[聊天室 App 实施路线图](/features/chat-app-roadmap) | 实时事件仍需结合运行中的 ChatHub 做人工观察 |
| 文档审核 / Wiki / Console Documents | `AdminGetReviewQueue / AdminGetDraftById / AdminReviewDraft`、`console.docs.review`、草稿 / 正文双版本校验、审核证据或发布 / 访问 / 回滚等既有治理改动后 | `Radish.Api.Wiki.http`、Console test / type-check / build、`npm run check:console-permissions`；涉及服务端边界时补 `WikiAuthoring*`、`WikiDocumentManagementServiceTests` 与 `AuthorizationBoundaryTests` | [作者协作使用说明](/guide/docs-author-collaboration)、[Console 权限覆盖矩阵](/guide/console-permission-coverage-matrix) | RequestChanges / Reject / Apply 与 Publish 分离；未审核、驳回及 Applied 但未发布正文均不得进入公开读取面 |
| 表情包 / Sticker | 表情包分组、条目 CRUD、批量上传、记录使用改动后 | `Radish.Api.Sticker.http` | [表情包系统设计方案](/features/emoji-sticker-system) | 贴图上传依赖附件能力时应连同附件脚本一起跑 |
| 附件上传 / 访问令牌 / 分片 | 上传、删除、临时令牌、分片、护栏校验改动后 | `Radish.Api.Attachment.Upload.http`、`Radish.Api.Attachment.Manage.http`、`Radish.Api.Attachment.Guardrail.http`、`Radish.Api.Attachment.Chunk.http`、`Radish.Api.Attachment.Token.http`、`test-attachment-upload.ps1`、`test-attachment-upload.sh` | [文件上传设计](/features/file-upload-design) | 附件链当前是最依赖测试素材与本地宿主的专题之一 |
| 限流 | 限流策略、边界返回、策略映射改动后 | `Radish.Api.RateLimit.Core.http`、`Radish.Api.RateLimit.Policy.http`、`Radish.Api.RateLimit.Edge.http`、`test-rate-limit.ps1`、`test-rate-limit.sh` | [文件上传设计](/features/file-upload-design) | 附件 / 高并发接口改动后经常要顺手回归这一层 |
| 其他专项 | 萝卜币、经验值、神评、多租户等专项改动后 | `Radish.Api.Coin.http`、`Radish.Api.Experience.http`、`Radish.Api.CommentHighlight.http`、`Radish.Api.Tenant.http` | 对应专题文档 | 当前更多是专题性校验，不纳入默认日常链 |

## 当前规范化脚本名

### 论坛

- `Radish.Api.Community.http`
- `Radish.Api.Forum.Core.http`
- `Radish.Api.Forum.Comment.http`
- `Radish.Api.Forum.Poll.http`
- `Radish.Api.Forum.Question.http`
- `Radish.Api.Forum.Lottery.http`

### 附件

- `Radish.Api.Attachment.Upload.http`
- `Radish.Api.Attachment.Manage.http`
- `Radish.Api.Attachment.Guardrail.http`
- `Radish.Api.Attachment.Chunk.http`
- `Radish.Api.Attachment.Token.http`

### 限流

- `Radish.Api.RateLimit.Core.http`
- `Radish.Api.RateLimit.Policy.http`
- `Radish.Api.RateLimit.Edge.http`

### 文档

- `Radish.Api.Wiki.http`

## 历史名称对照

以下旧名称在规范化后已不再作为当前入口使用：

- 历史 `Radish.Api.Forum.http`
  - 当前按主题拆为 `Community / Forum.Core / Forum.Comment / Forum.Poll / Forum.Question / Forum.Lottery`
- 历史 `Radish.Api.Attachment.http`
  - 当前按主题拆为 `Attachment.Upload / Manage / Guardrail / Chunk / Token`
- 历史 `Radish.Api.RateLimit.http`
  - 当前按主题拆为 `RateLimit.Core / Policy / Edge`

如果某份专题文档仍引用旧名称，以本页和 `Radish.Api.Tests/HttpTest/README.md` 为准，并在下一次触达对应专题时顺手修正文档。
