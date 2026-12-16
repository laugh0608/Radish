# 2026-12-07 日终文档回顾

按北京时间核对 `dev` 当日提交。收工文档提交前，代码基线为 `b76e5f03`。下表回顾 6 个开发提交，并引用各批次的实际验收记录。

## 当日提交与证据

| 提交 | 变更与验收 |
| --- | --- |
| `1c49206f` | 通知未读摘要按 Message 连接配置复用 SQL，每次独立绑定参数。SQLite 和 PostgreSQL 通过正确性及映射隔离验证，5% 与 80% 软删的大样本热读 P95 均下降。[复验记录](./notification-inbox-summary-review-2026-12-01.md#summary-sql-reuse-validation) |
| `1adcf13f` | 首次发布合格公开主题触发徽章，复用 Main Outbox、站内通知和个人主页。本人控制公开展示，Console 可以带原因授予和撤销。[公开主题验收](./community-badges-first-topic-2026-12-07.md) |
| `4184e2cd` | 采纳事务登记回答徽章任务。消费时复核采纳事件与可见性，后续撤销保留已授徽章并隐藏来源链接。[回答采纳验收](./community-badges-accepted-answer-2026-12-07.md) |
| `6c97c43a` | 文档所有者亲自提交的共享稿经他人审核应用，首次形成公开 Wiki 贡献时授予徽章。审核应用和公开切换均有双库及隔离 Web 证据。[Wiki 贡献验收](./community-badges-wiki-contribution-2026-12-07.md) |
| `0a6a57ea` | 公开 Wiki 目录 API Key 试点通过隔离验收，覆盖签发、轮换、撤销和应用级共享额度。试点配置默认关闭。[API Key 验收](./integration-api-key-wiki-catalog-2026-12-07.md) |
| `b76e5f03` | 农场接入 Workbench。双库验证并发、回滚和重试。桌面视口领种并播种，手机模拟视口在实际五分钟成熟后收获并再次播种。[农场验收](./farm-first-loop-2026-12-07.md) |

通知定向回归已通过。扩大筛选时，轻回应和关注日志用例发生超时，其中一个用例在换回上一版通知仓储后仍超时。这些运行结果留待排查，已从通过数中排除。[复验记录](./notification-inbox-summary-review-2026-12-01.md#summary-sql-reuse-validation)

## 文档核对与接续

- 公开目录试点的授权与限额、徽章治理、Main 迁移、通知 SQL 复用及 `/farm` 登录回流已对齐专题与使用入口。[开放平台](../features/open-platform.md) · [Console 模块](../guide/console-modules.md) · [数据库总览](../guide/database-overview.md) · [私域复访入口](../frontend/private-web-revisit.md)
- 架构图以 `b76e5f03` 为代码基线，合并重复徽章状态，核对通知、徽章、试点 API Key、农场与牧场的上下游。源码候选、隔离验收和正式发布分别标记。[项目架构与进度图](../architecture/architecture-map.html)
- 下一轮评审牧场的一种动物、一个栏位和一次喂养对应一次产出。实施前确认消耗、等待时长、缺料恢复和双库并发幂等。受信插件接续排队，客户端建设继续暂停。[接下来的事项](../planning/current.md#接下来的事项)
