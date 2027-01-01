---
maintenance: living
---

# 前端应用集成架构决策

新增功能先按用户任务确定入口。浏览器页面归入 Client 或 Console，原生需求按[多壳层策略](shell-strategy.md)评估。旧 WebOS 的窗口类型只用于维护存量功能。

## 正式 Web 入口

| 用户任务 | 承载与入口 | 接入时核对 |
| --- | --- | --- |
| 浏览、分享和搜索 | `radish.client` 的 `/discover`、`/forum`、`/docs` 等公开路径 | 普通浏览器 `/` 默认进入 `/discover`。详情支持直接访问、刷新与来源返回 |
| 创作、个人事务和复访 | `radish.client` 的 `/forum/compose`、`/me`、`/notifications` 等路径 | 明确登录、权限和恢复行为。需要功能导航时复用 `/workbench` |
| 治理、权限、审计与运营 | 独立 `radish.console` 应用，Gateway 路径 `/console/` | 由 Console 自行鉴权，按[跨应用导航契约](client-console-navigation-contract.md)传递目标与受控返回路径 |

Client 的入口分派见 [entryRoute.ts](https://github.com/RadishIntelligence/Radish/blob/dev/frontend/radish.client/src/bootstrap/entryRoute.ts)。公开、作者和私域页面应核对 PC 与移动浏览器两种布局，API 和共享组件分别从 [@radish/http](http-client.md) 与 [@radish/ui](ui-library.md) 接入。

## Client 与 Console 的跳转

两个 SPA 通过真实 URL 联动，各自负责路由、登录恢复和权限状态。`backTo` 表示回到产品端的路径，`returnTo` 只用于 Console 内部返回。跨应用不透传凭据、用户快照或表单状态，不用 iframe 嵌入治理界面。

## 历史兼容与排障

首版 WebOS 按内置应用、窗口和外部应用区分桌面行为。排查 `/desktop` 的既有图标、Dock 或窗口问题时，参阅 [WebOS 兼容说明](webos-quick-start.md) 和 [AppRegistry.tsx](https://github.com/RadishIntelligence/Radish/blob/dev/frontend/radish.client/src/desktop/AppRegistry.tsx)。无需为新 Web 页面注册桌面窗口。Tauri 已弃用。

旧桌面打开 Console 时，[resolveConsoleExternalUrl](https://github.com/RadishIntelligence/Radish/blob/dev/frontend/radish.client/src/desktop/externalAppUrl.ts) 对本地开发地址单独处理。主机名匹配 `localhost`、`127.0.0.1` 或 `::1` 且端口为 `3000` 时使用 `http://localhost:3100/console/`，其他情况使用 `/console/`。该函数通过 `URLSearchParams` 附加 `backTo`，默认值为 `/desktop`。这个默认返回位置只适用于该兼容入口。
