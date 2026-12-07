# 社区贡献徽章首次公开 Wiki 贡献获批验收

2026-12-07，在 `dev@4184e2cd` 上实现第三条社区徽章规则。Main 迁移 `20261207_028_wiki_contribution_badge` 登记启用时点和审核来源。[规则与展示契约](../features/community-badges.md#首次公开-wiki-贡献获批)

## 自动化

- SQLite 定向回归 105 项通过。覆盖 Wiki 审核与发布、访问策略、作者身份、通知和此前两条徽章。
- PostgreSQL 17.10 ARM64 实跑三条徽章集成用例。Wiki 覆盖迁移重入、先审核后公开、已公开文档的审核应用、管理员代交、自审和历史审核排除、并发去重、来源隐藏及审核事务回滚。
- 严格解决方案构建零警告。Client、Console 和 `@radish/http` 类型检查及两个前端构建通过。Console 权限检查通过，仍提示已有 Hangfire 权限项，前端构建仍有分包体积提示。

## 隔离 Gateway

- 临时 SQLite 的 `doctor / apply / verify` 全部通过。PC `1920×1080` 从 Console 审核应用合成投稿，文档仍未发布，队列没有徽章任务。随后单独公开发布该版本，Main Outbox 写入一条徽章评估任务。
- PC 作者收到通知，确认徽章默认仅本人可见，再主动公开展示。匿名移动浏览器 `390×844 @ DPR 3` 从公开主页直接打开 Wiki 正文。
- PC Console 将文档转回草稿后，移动主页仍显示徽章，来源链接消失。数据库留存一条成功的徽章评估任务和一条有效授予。
- 隔离 Web 进程、临时 SQLite、证书及一次性 PostgreSQL 容器已回收。
