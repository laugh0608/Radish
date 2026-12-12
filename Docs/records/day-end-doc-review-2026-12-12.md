# 2026-12-12 日终文档回顾

按北京时间核对 `dev` 当天的提交。下表列出截至代码基线 `032c6bf0` 的 7 个提交。三次本机联验使用同一版本号的不同候选，按应用目录摘要区分。

## 当日提交

| 提交 | 代码与规划对照 |
| --- | --- |
| `c7b69a49` | 明确[牧场和受信插件的评审条件](../planning/community-platform-next-proposals.md#farm)，区分源码候选与历史测试标签。牧场缺少明确的复访场景和产物用途，随后决定暂缓。 |
| `14e8470f` | Auth 新增默认关闭的[匿名实例发现](../frontend/client-server-connection-plan.md#discovery)。macOS 游客可以校验、确认保存和复验候选地址。此时仍只允许登录构建服务器。 |
| `64487ef4` | macOS 绑定实例和账户，分开保存候选与已启用服务器，切站时重建会话与业务页面。应用下限调整到 13.0，测试目标为 14.0。[构建准备](./f4-flutter-native-macos-dual-instance-preparation-2026-12-12.md)与[双实例主流程](./f4-flutter-native-macos-dual-instance-runtime-2026-12-12.md)记录了同一份 `5b8a90d92baa` 候选的 A → B → A、登录、参与、退出和故障恢复。 |
| `b7c4eeca` | 首次日终文档提交，整理本机联验记录，校准鉴权、问答和评论契约，将 Gateway 标准发现入口列入后续评估。 |
| `e77cbf6c` | 评论编辑按 UTC 计算期限并记录修改时间。补齐五分钟边界、不同时间类型和管理员例外的测试。 |
| `4924a06c` | Flutter 保护详情页六类输入，提交期间拦截返回。创建回答后校验单条回执并按回答 ID 合并，保留已加载的回答与采纳状态。 |
| `032c6bf0` | macOS 冷启动等待必要的刷新和保存，支持跳过钥匙串等待。刷新过程中拦截切站，退出后拒绝迟到结果。前台回调通知沿用一次性读取和校验。 |

## 复验候选与代码提交

| 候选 | 本机观察及验证范围 |
| --- | --- |
| [论坛详情 `944db17cecac`](./f4-flutter-native-macos-detail-leave-2026-12-12.md) | 两站同编号帖均验证六类输入的返回、提交和重新进入。评论编辑按 UTC 判断五分钟边界。回答成功后按单条回执合并，保留采纳状态。Flutter 全量 560 项、后端合并筛选 214 项通过。 |
| [会话与回调 `e92b273b69bf`](./f4-flutter-native-macos-session-recovery-2026-12-12.md) | A 站验证登录，B 站验证游客切换。三个并发 401 只刷新一次。刷新超时保留记录，退出后迟到的成功结果不恢复身份，窗口已在前台也能消费回调。Flutter 全量 581 项、Swift 7 项通过。 |

按[输入摘要算法](./f4-flutter-native-macos-detail-leave-2026-12-12.md)从 Git 重算，`4924a06c` 与 `032c6bf0` 的 Flutter 输入分别匹配 `944db17cecac` 和 `e92b273b69bf` 的记录。提交前复跑 Flutter 全量 581 项、评论编辑 13 项及 Flutter 静态分析，均通过。各批测试数分别属于对应候选，不累加。

系统钥匙串的等待与跳过在中间候选上验证，跳过后的迟到读取由组件测试覆盖。实际运行仅覆盖 Apple Silicon 上的 macOS 27.0.1。官方服务、最低系统与 Intel 实机、跨正式签名升级和分发仍需另验。临时服务、浏览器资料、凭据与数据均按各批记录清理。

## 文档与架构图

- 对照[鉴权指南](../guide/authentication.md#oidc-metadata)、[Gateway 路由](../guide/gateway.md#oidc-discovery)与[客户端连接规划](../frontend/client-server-connection-plan.md#dual-instance)，区分原生实例发现、标准 OIDC 发现与 API 本地验签。修正了旧端口和预设公钥路径。
- 对照[帖子详情](../features/flutter-native-product-ui-design.md#forum-detail-leave)、[问答契约](../features/forum-answer-lifecycle-governance-design.md#answer-mutation)与[编辑历史](../features/forum-edit-history.md)，明确首屏最多 20 条、分页与写入回执的不同用途。
- [架构与进度图](../architecture/architecture-map.html)按 12 月 7 日至 12 日本周变更复核。通知摘要、贡献徽章、API Key 试点和农场延续已验结论。牧场暂缓，Windows 与 Linux 留到发布准备期。核对 168 个节点、19 个 .NET 工程及 51 条直接工程引用，补齐 Native 详情页与评论、轻回应、问答的关联。

## 下次接续

[第一项](../planning/current.md#接下来的事项)是评估 Gateway 的标准 OIDC 发现入口。隔离前端目标时，两站的发现文档都返回 502，原生固定路径可用。先确认自动发现的使用方，对照 Auth 和 Gateway 返回的文档、签发方与实际公钥地址，再决定是否需要精确转发。日终复核未改变路由或重新启动服务。
