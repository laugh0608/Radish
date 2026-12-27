# macOS 双实例论坛详情页返回复验

2026-12-12，在 Apple Silicon 上复验[上一轮 A → B → A 发现的丢稿问题](./f4-flutter-native-macos-dual-instance-runtime-2026-12-12.md)。两站各六类输入均能[继续编辑与明确放弃](../features/flutter-native-product-ui-design.md#forum-detail-leave)。首轮还发现评论编辑过早超时和回答已写入却报错。修复后，同一份最终候选在 A、B 分别完成六类提交和重进回读。两库内容、修订与提交结果一致，未见串站、重复回答或放弃内容入库。

## 环境与候选

- `dev@64487ef4` 加本轮工作区改动，`26.8.2+1`，development 配置，`com.radish.client`。macOS 27.0.1 arm64、Xcode 27.2、Flutter 3.44.0。应用下限 13.0，Release 含 arm64 与 x86_64，本轮只实际执行 arm64。
- 两站各在专用目录使用 .NET 10 执行 `dotnet Radish.DbMigrate.dll apply`、`doctor` 并通过。两套 SQLite、签名与加密密钥、实例 UUID 独立，HTTPS 使用本机已有信任。Gateway / API / Auth 只监听回环地址，A 为 `5000 / 5100 / 5200`，B 为 `5500 / 5510 / 5520`。修复后重建宿主，沿用各站原库与端口，无需迁移。
- 两站各一篇公开标识不同的问答帖，内部编号均为 `861212000002`，作者均为测试账户 `20002`。从论坛列表进入。两份 Chrome 本机测试资料均未登录 Google，先用无凭据探测确认授权链接落在对应资料。切换前先退出，核对 v2 会话与授权尝试已清空。仅保存 B 时仍停在 A，复验并确认切换后 B 游客和同号账户最初均看到原文、零评论、零回答。

三份本机候选使用相同版本号，以应用目录摘要区分。封存路径为 `artifacts/native-connection/Radish-26.8.2-macos-local-<应用摘要前 12 位>.zip`。保留上一轮 `5b8a90d92baa` 封存包，四份 ZIP 均已核对。

| 阶段 | Flutter 输入 SHA-256 | 应用目录 SHA-256 | ZIP SHA-256 |
| --- | --- | --- | --- |
| 返回保护 | `fd970d8c432df6decf87f785583a9d4ac098351454117405b84447b1faa0ec20` | `bbff742350d1134bb4fd67ebcd689f4aeea55c329f467a9d4a29957b9fa3bfcc` | `0b1ccc10cd37e4c404b386195101ac75f14f6379bd4f8c3194cb3a423d65ac70` |
| 时间与回执修复 | `fbdcc44e1445d97fbc63a8e0f85926f6a0b76282cddf2c824316889aa9b8bf80` | `0ac9ab598890579031272e922f294784405037734d434ec959bf9b82af6824b1` | `f4581e026456c6c4217f64453c23a907258ddc12c6d0cdcdd92f965c95a93b2b` |
| 最终顺序复验 | `318032ed6604dace1a9123618ec4fac866c249698ae787aeb62063ef6974b57c` | `944db17cecac00d11c9fa48cd31542dd572940eac8b16362c5db35d84082bf01` | `f22c4675d31ca3d311131f88363e5154b21828a23fe596e0a49df9e32322ddbc` |

Flutter 输入摘要从仓库根目录执行以下命令生成，只覆盖应用源码、macOS 工程和依赖清单。

```sh
git ls-files -z --cached --others --exclude-standard -- Clients/radish.flutter/lib Clients/radish.flutter/macos Clients/radish.flutter/pubspec.yaml Clients/radish.flutter/pubspec.lock | LC_ALL=C sort -z | xargs -0 shasum -a 256 | shasum -a 256
```

首次增量 `flutter build macos --release --no-pub` 返回成功，但深度核验发现外层签名与 `App.framework` 不一致。移出无效生成物后按原命令重建，未运行不合格产物，未补签或调整全局 SDK。各候选的构建目录和解包副本均通过[候选核验脚本](../../clients/radish.flutter/tool/check-macos-candidate.mjs)的目录摘要、双架构与递归 ad-hoc 签名检查。

## 按候选复验

### 首份候选 bbff742350d1

两站的根评论、回复、轻回应、回答、正文编辑和根评论编辑分别输入放弃标记。点击顶部返回，选择「继续编辑」，核对原内容并追加字符。再次返回并选择「放弃并离开」，重进后没有放弃的内容。两个编辑框仅打开、未修改时都可直接离开。另用不同内容提交，根评论、回复和轻回应均成功并可重新进入回读。A 正文更新至第 2 版。首次复验因锁屏暂停，六个宿主正常退出。

- 两站均有发布不足两分钟的根评论被拒绝编辑，提示已超过五分钟。失败后仍能续写，放弃后原文保持第 1 版。[仓储](../../src/Radish.Repository/Base/BaseRepository.cs)保存 UTC，SQLite 读回的无时区值按[时间语义](../guide/time-semantics.md)代表 UTC。[原评论编辑逻辑](../../src/Radish.Service/CommentService.cs)用本地时间相减，在本机多算八小时。现用一次 `TimeProvider` UTC 读数计算窗口并记录修改时间，保留[五分钟边界和权限规则](../features/forum-edit-history.md)。
- 两站各首次提交一条回答，界面均报缺少顶层 `voPostId`，输入保留。未重试，放弃本地输入后重进，均有一条回答、一次基线修订和一次成功提交。[回答接口](../../src/Radish.Api/Controllers/QuestionController.cs)实际返回 [PostAnswerMutationVo](../../src/Radish.Model/ViewModels/ForumQuestionLifecycleVo.cs)。[Flutter 仓库](../../clients/radish.flutter/lib/features/forum/data/forum_repository.dart)已改为优先使用公开标识并读取单条回执。[详情控制器](../../clients/radish.flutter/lib/features/forum/presentation/forum_detail_controller.dart)核对帖子与作者，按回答 ID 合并，保留已有回答和采纳状态。未修改服务端回答接口，未自动重发。

### 中间候选 0ac9ab598890

- 保留上一份本机 ad-hoc 构建的 B 站测试会话时，新候选曾停在「正在恢复会话」。同时观察到系统 `SecurityAgent` 进程，原因未确定。未操作系统安全提示，退出后仅清除本轮创建的 B 站 v2 临时会话，重新登录 B 后继续。此项不作为跨构建保留登录的通过证据。
- B 正文更新至第 2 版。新根评论发布后 31.619125 秒保存成功，版本从 1 升至 2。原根评论此时确已超过五分钟，拒绝编辑后仍能续写并明确放弃。
- B 第二条回答直接提交成功，旧回答仍在。首屏把新回答插在旧回答前面，重进后顺序反转。核对[详情默认排序](../../src/Radish.Service/Posts/PostService.Query.cs)，采纳项优先，其余按创建时间升序。补充回归并改为追加新回答，退出 B 后切回 A。

### 最终候选 944db17cecac

同一份解包应用先后登录 A、B。两站分别核对匿名实例发现、公开详情、原生界面和数据库，测试内容有独立的站点标记。

| 输入 | A、B 结果 |
| --- | --- |
| 根评论 | 各发一条新根评论，直接返回，重进可见。另保留未发根评论，同时发布轻回应，返回仍询问是否放弃。继续编辑能追加字符，明确放弃后该稿未入库。 |
| 回复 | 对本站已编辑的根评论另发回复，重进展开后新旧回复均可回读。父评论、根评论、实际回复对象和原文快照一致。 |
| 轻回应 | 两站均提交成功，重进后新旧两条都在。仅清空本次提交的输入。 |
| 回答 | A 新增第 2 条，B 新增第 3 条。即时列表与重进后的内容和顺序一致，原回答保留。逐条核对公开标识、基线修订和提交结果，没有重复。 |
| 正文编辑 | 两站正文都从第 2 版保存至第 3 版，直接返回并重进，内容和修订一致。 |
| 根评论编辑 | A 发布后 20.474048 秒、B 发布后 25.341365 秒保存成功，分别从第 1 版升至第 2 版，重进可回读。A 另测过期原评论被拒绝，输入仍可续写，放弃后原文保持第 1 版。 |

## 停服后的累计核账

以下为三个候选累计结果。以只读方式检查两站 SQLite，`integrity_check` 均为 `ok`，`foreign_key_check` 均为空。两站帖子公开标识不同，回答公开标识无交集。正文、评论、回答、轻回应和相应修订里均无另一站或已放弃的标记。

| 站点 | 正文版本 / 编辑修订 | 根评论 + 回复 / 评论修订 | 轻回应 | 回答 / 回答修订 | 成功提交记录 |
| --- | --- | --- | --- | --- | --- |
| A | 3 / 2 | 2 + 2 / 5 | 2 | 2 / 2 | 9 |
| B | 3 / 2 | 3 + 2 / 7 | 2 | 3 / 3 | 12 |

逐项比对 `ContentSubmissionRecord` 和结果 ID，A 的回答创建、评论创建、正文编辑、评论编辑依次为 2、4、2、1 次，B 为 3、5、2、2 次。轻回应单独核对，不计入该表。

## 离线验证与清理

- `flutter analyze --no-pub` 通过。论坛列表和详情两套测试 99 项通过，包含在 `flutter test --no-pub` 的 560 项全量结果内。提交中返回、同账户重新登录后迟到的回答回执和 iOS 侧滑以组件测试为据。重复回执不得覆盖采纳结果，空白帖子标识不得发出请求。
- `dotnet build Radish.Api/Radish.Api.csproj --no-restore` 通过，后端评论编辑、日志、贴图输出、问答契约、仓储、修订和写入事务两组定向测试分别通过 182 和 32 项，合并筛选通过 214 项。另在 UTC、Asia/Shanghai 和 America/Los_Angeles 三种进程时区各复跑 [13 项评论编辑测试](../../tests/Radish.Api.Tests/Services/CommentEditHistoryServiceTest.cs)，覆盖一分钟、恰好五分钟、超出五分钟一个时钟刻度和管理员例外。没有更改系统时区。
- 额外启用 `--blame-hang` 时，沙盒内两次分别触发 45 秒与 4 分钟无进展超时，均停在 `CommentControllerLoggingTests.NormalValidationAndBusinessRejections_ShouldKeepQuietResponses`。仅在测试进程设置 `DOTNET_HOSTBUILDER__RELOADCONFIGONCHANGE=false` 后，214 项通过。沙盒外保留诊断选项和默认配置，该方法的 4 个场景单独通过，合并复测 214 项也全部通过。此对照没有改变项目配置，尚未确认等待的具体原因。
- 两站正常退出，v2 会话和授权尝试均恢复为测试前的不存在状态。应用与六个宿主已退出，端口已释放。已复核原有回调注册、默认处理程序和应用偏好，原偏好文件逐字节一致。经逐份核名确认，已从 Chrome 删除两份本轮临时资料，保留并回到原窗口。临时目录、密钥、数据库、日志与解包副本已清理。未改动旧版会话、开发库、默认浏览器或系统信任。
- 结论限于本机 macOS 原生详情页与两套自部署实例。跨 ad-hoc 构建保留登录、强制令牌过期与真实网络竞态仍待核对。未覆盖其他系统实机、最低系统实机、官方端点、正式签名、公证或分发。
