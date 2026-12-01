# 2026-12-01 日终文档回顾

以北京时间的提交时间核对本地仓库。在日终文档提交前，当天可达的提交共 10 个，包含 PR #78 的合并及其包含的独立审计门禁提交。复核基线为 `dev@0f2507d2`。

## 当日提交与证据

| 提交 | 变更与验收 |
| --- | --- |
| `ffb20ab6` | 移除 PR 与候选入口的 npm / NuGet 独立审计门禁，手动诊断由 `check:dependency-security` 提供。核对了 `Candidate Quality` 的六个组件和实际镜像发布的裁决入口。[验证基线](../guide/validation-baseline.md) · [镜像发布策略](../guide/image-vulnerability-gate.md) |
| `60bfa88d` | PR #78 将普通 Web 会话、账号停用与撤销、Scalar 公开 Issuer、WebOS 凭据隔离和频道已确认消息状态修复，以及 Flutter 字体准备、仓库二进制资产规则和架构图合入 `master`。`dev` 已回灌并推送到同一提交。这一轮普通 Web 隔离候选已有浏览器证据，正式开关保持关闭。[会话候选复核](./day-end-doc-review-2026-11-28.md) · [二进制资产门禁](../guide/validation-baseline.md#二进制资产门禁) |
| `3d5fcba5`、`d4b9e5f4` | 建立论坛分页和通知收件箱的 SQLite / PostgreSQL 软删除基线。论坛公共区热点集中在计数，通知热点集中在加载未读行后汇总。[查询基线](./soft-delete-query-baseline-2026-12-01.md) |
| `6816c16a`、`af5b055f` | 对照论坛计数覆盖索引的两库收益、索引体积和 SQLite 写入成本，核对租户范围、总数和页内顺序。PostgreSQL 的仅索引结果来自 `VACUUM` 后的只读样本。[双库对照](./forum-count-index-probe-2026-12-01.md) |
| `28f1928b`、`2c9c555e` | 通过 Main 库有序迁移 `20261201_025_forum_post_list_covering_index` 为原索引追加 `IsEnabled`。SQLite 与隔离 PostgreSQL 通过新旧库、重复应用、异常结构和失败回滚验证，以及多租户分页对照。[迁移验收](./forum-count-index-probe-2026-12-01.md#迁移验证) |
| `06956270`、`0f2507d2` | SQLite 复现旧 revision 与新分类计数混读，随后接入单条摘要聚合和分页前的 revision 标量读取。SQLite 验证了并发游标、历史数据、旧接口和查询计划。严格构建零警告，非 PostgreSQL 定向回归 90 项通过。大收件箱摘要变快，小样本的 P95 增量已登记，PostgreSQL 验收待执行。[通知聚合评审与实测](./notification-inbox-summary-review-2026-12-01.md#sqlite-implementation-validation) |

## 文档核对与接续

- 通知 API 指南已对齐 `InboxCursor` 的三项字段、400 与 409 的响应、全收件箱摘要与分组动作响应。查询实现和事务边界由通知专题与数据库总览承载。[通知 API](../guide/notification-api.md) · [通知专题](../features/notification-center-deepening.md#notification-inbox-read) · [数据库总览](../guide/database-overview.md)
- 项目架构与进度图已按 `0f2507d2` 重新核对当日涉及的论坛、收件箱、会话和交付节点。论坛索引、通知读路径和候选发布分别标记各自的验收范围。[项目架构与进度图](../architecture/architecture-map.html)
- 下一轮先取得隔离 PostgreSQL 启动授权，再验证通知摘要的两个回归用例及高、低软删比例的性能对照。依据双库结果收口摘要批次，再决定是否评审分页总数查询。论坛索引的发布候选演练另核备份恢复、停写窗口、重建时间和空间余量。[接下来的事项](../planning/current.md#接下来的事项)
