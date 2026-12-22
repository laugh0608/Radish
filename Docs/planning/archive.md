---
maintenance: living
---

# 已完成摘要

> 本页只保留 **已完成里程碑的摘要**，不展开过程细节。
>
> 过程记录请查看 [开发日志](/changelog/)，当前阶段请查看 [开发路线图](/development-plan)。

## 已完成里程碑

| 里程碑 | 状态 | 关键结果 |
| --- | --- | --- |
| M1 | ✅ 已完成 | API / 数据库 / 前端脚手架基线建立 |
| M2 | ✅ 已完成 | 分类 / 帖子 / 评论聚合与基础 CRUD |
| M3 | ✅ 已完成 | `Radish.Auth`、OIDC、客户端管理能力 |
| M4 | ✅ 已完成 | WebOS 骨架、OIDC 登录、论坛应用基线 |
| M5 | ✅ 已完成 | 文件上传、图片处理、MarkdownEditor 集成 |
| M6 | ✅ 已完成 | 萝卜币奖励链路与钱包展示 |
| M7 | ✅ 已完成 | SignalR 通知中心与实时消息推送 |
| M8 | ✅ 已完成 | 经验值、等级体系、徽章、排行榜 |
| M9 | ✅ 已完成 | 商城、库存、订单、背包、权益能力 |
| M10 | ✅ 已完成 | Console 主流程、商品 / 订单 / 报表 |
| M11 | ✅ 已完成 | 萝卜坑收口、论坛增强、表情包 / Reaction 主链路 |
| 第一开发阶段（M12-M15 收口） | ✅ 已完成 | 社区首版、验证基线、宿主运行基线、最小交付与部署基线，以及 `v26.3.2-release` 首次真实发布闭环 |
| 第二开发阶段：社区深化与多端化 | ✅ 已完成 | 公开内容壳层、Flutter Android MVP、Tauri + WebOS 桌面壳、多端分工、产品功能补全与治理收口已完成首批闭环 |

## 第一开发阶段收口事实

- `2026-04-06`，`v26.3.2-release` 已完成真实发布，首版从“可开发、可联调”推进到“可真实发版、可真实部署、可形成真实回滚预案”
- [首版 dev 边界](/planning/dev-first-scope) 与 [首版 dev 功能矩阵状态表](/planning/dev-first-status-matrix) 当前可视为第一开发阶段范围与结果的归档依据
- `M14` 与 `M15` 当前继续保留，但角色已经从“当前产品主线”转为“维护线基线”
- `2026-04-07`，官方规划已切换到第二开发阶段：社区深化与多端化

## 第二开发阶段收口事实

- `2026-05-13`，第二开发阶段完成收口评审与归档判断，结论为 Go。
- Web 浏览器方向已收束为公开内容壳层，覆盖 forum / docs / `u/:id` / leaderboard / shop / discover 首批公开路径。
- Android / iOS 方向已收束为 Flutter 移动原生路线，Android MVP 已完成第一轮 RC 验收，`P2-C5-A` 已补齐通知回流与个人复访轻操作首批高价值已登录链路。
- Windows / macOS / Linux 方向已收束为 `Tauri 壳 + WebOS 桌面工作台`，正式签名、自动更新和公开分发事项后置到真实对外分发前。
- 后端 + Console、商城、经验治理、安全尾项、权限种子一致性、构建 warning 与 WebOS 萝卜坑工作流已完成当前收口，后续只处理新暴露的安全 / 授权一致性或主路径 `P0/P1` 问题。
- [第二阶段收口评审](/planning/phase-two-closure-review) 当前可视为第二开发阶段归档依据。

## 详细记录入口

- [开发日志索引](/changelog/)
- [2026-04 开发日志](/changelog/2026-04)
- [2026-03 开发日志](/changelog/2026-03)
- [2026-02 开发日志](/changelog/2026-02)
- [2026-01 开发日志](/changelog/2026-01)
- [2025-12 开发日志](/changelog/2025-12)
- [2025-11 开发日志](/changelog/2025-11)
- [2025-10 开发日志](/changelog/2025-10)

## 第三阶段及后续交付

第二阶段的 Tauri 选择仅反映当时决策，现行产品线见[多壳层策略](../frontend/shell-strategy.md)。[第三阶段](phase-three-real-usage-contract-governance.md)已完成。P3-12 的候选推进顺序仅供追溯，[E8 的 Q4](p3-12-e8-release-engineering-maturity-security-closure.md)与 P3-8 仍按实际触达范围维护，适用方式见[维护策略](post-release-maintenance-feature-completion.md)。

- F1–F3 分别处理[商城履约](../features/shop-product-effect-entitlement-fulfillment.md)、[主题](../frontend/visual-theme-spec.md)和[国际化](../frontend/i18n-completion-governance.md)。
- F4 已交付分组见[路线图](../development-plan.md)，包括 Web 通知与聊天、知识贡献、治理和互动、激励与页面族。Native 分平台记录，见[验收索引](../records/index.md)。F4 总阶段仍按[当前计划](current.md)判断。
- [11 月规划复核](../records/planning-closeout-2026-11-10.md)与[12 月社区提案](community-platform-next-proposals.md)保留选题依据。

## 早期范围、阶段计划与候选包

原文中的“当前”“下一步”和验证结果以各文登记日期、候选和环境为限。执行顺位统一读取[当前进行中](current.md)。

- [首版 dev 边界](dev-first-scope.md)
- [首版 dev 功能矩阵状态表](dev-first-status-matrix.md)
- [多端客户端路线评估方案](multiplatform-client-route-evaluation.md)
- [P3-10 Web-first 信息架构与下一批开发任务选择](p3-10-cross-platform-information-architecture.md)
- [P3-11 发布候选整备与轻量复访补齐](p3-11-release-candidate-light-revisit.md)
- [P3-12-E8-Q 正式发布工程成熟度与安全收口](p3-12-e8-release-engineering-maturity-security-closure.md)
- [P3-12-E 正式产品成熟度与质量硬化](p3-12-product-maturity-quality-hardening.md)
- [P3-12 Web 完全化与 WebOS 收束](p3-12-web-completion-webos-retirement.md)
- [P3-5-D 详情首包 HTML 可见性方案评审](p3-5-d-html-first-paint-visibility.md)
- [P3-8-A 多端功能缺口与 UI 设计入口审计](p3-8-a-feature-ui-audit.md)
- [P3-8 多端功能补全与 UI 设计治理](p3-8-multiplatform-feature-ui-governance.md)
- [P3-9 真实使用主路径产品化与发布候选整备](p3-9-real-usage-release-candidate.md)
- [第三开发阶段：真实使用增长与长期契约治理](phase-three-real-usage-contract-governance.md)
- [第二阶段收口评审](phase-two-closure-review.md)
- [第二开发阶段：社区深化与多端化](phase-two-community-multiplatform.md)
- [Phase 2-3 Flutter 客户端 MVP](phase-two-flutter-client-mvp.md)
- [第二阶段产品功能补全规划](phase-two-product-completion.md)
