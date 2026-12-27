---
maintenance: living
---

# 经验值与等级系统设计方案

## 拆分说明

原 `experience-level-system.md` 内容较长，为便于阅读已拆分为多篇文档；章节编号保持不变。

## 文档导航

- [2. 核心概念](/guide/experience-level-core-concepts)
- [3. 经验值获取机制](/guide/experience-level-earning)
- [4-6. 后端设计（数据库/业务逻辑/API）](/guide/experience-level-backend)
- [7. 前端展示设计](/guide/experience-level-frontend)
- [8-11. 性能、安全、运维与测试](/guide/experience-level-ops)
- [公开经验榜与等级测试](experience-level-testing.md) · [排行榜资格与隐私](../features/leaderboard.md)
- [12-14. 实施计划、待确认问题与参考资料](/guide/experience-level-roadmap)

---

## 1. 系统概述

经验值系统是 Radish 社区的用户成长激励体系,通过社区互动积累经验值,提升用户等级,并获得对应的身份标识和特权。系统设计遵循"易上手、难精通"的成长曲线,让新用户快速获得成就感,同时为活跃用户提供长期目标。

**核心设计原则**:
- **公平性**:经验值获取透明,规则明确,防刷机制健全
- **成长性**:等级曲线合理,既有短期激励,也有长期目标
- **可扩展性**:等级配置化,支持动态调整和扩展
- **文化认同**:修仙体系等级昵称,增强社区文化氛围

---

## 1.1 当前前端承接状态

- 纯 Web 正式入口由 `/me` 展示经验摘要，并通过 `/me/experience` 承接等级进度、趋势、来源分布和分页流水。
- `Frontend/radish.client/src/apps/experience-detail/ExperienceDetailApp.tsx` 同时保留为 WebOS `/desktop` 历史兼容应用；`ExperienceDisplay` 只承担桌面状态展示。
- `@radish/ui` 的 `ExperienceBar` 是共享展示组件，由 client 注入 labels、数字、百分比和日期 formatter，不持有宿主语言状态。
- 系统经验类型只按稳定 `voExpType` 解析宿主词元；未知类型显示原始稳定值，`voExpTypeDisplay` 不参与控制或本地化。
- 等级名称、交易备注和冻结原因属于配置或人工内容；没有稳定本地化标识时保持原文。
- Console 继续承担经验配置治理、人工复核和运营管理链路，不与 client 展示词元互相推导。
- Flutter 登录态我的页提供“查看经验记录”只读入口，展示等级、当前经验、总经验、升级进度、冻结状态和最近经验流水。
- Flutter 最近流水用于用户移动端自查经验来源，不替代管理员复核或等级配置治理。
- Flutter 当前不开放经验调整、冻结治理、规则配置或管理员复核。
- 正式公开主页只从 `UserPublicProfileVo` 消费当前等级与等级名安全投影；总经验、进度、排名和冻结状态仍属于本人 / Console 边界，不因公开展示等级而放宽经验 API。

---
