# Radish Client

面向 PC 与移动浏览器的用户侧 Web 应用。普通浏览器访问 `/` 默认进入 `/discover`。论坛入口为 `/forum`，公开文档入口为 `/docs`，功能地图为 `/workbench`。`/desktop` 仅保留旧 WebOS 兼容路径。路由分派见 [entryRoute.ts](src/bootstrap/entryRoute.ts)。

## 开发与验证

按[快速开始](../../docs/guide/getting-started.md)准备工作区和后端服务，在仓库根目录执行所需命令。

```bash
npm run dev --workspace=radish.client
npm exec --no --workspace=radish.client -- tsc -p tsconfig.app.json --noEmit
npm exec --no --workspace=radish.client -- tsc -p tsconfig.node.json --noEmit
npm run lint --workspace=radish.client
npm run test --workspace=radish.client
npm run build --workspace=radish.client
```

根 `tsconfig.json` 仅声明项目引用，当前 `type-check` 检查 0 个文件。应用与 Vite 配置需分别检查，详见[验证基线](../../docs/guide/validation-baseline.md)。

Vite 开发入口为 `http://localhost:3000/`，经 Gateway 联调使用 `https://localhost:5000/`。构建变量采用 `VITE_` 前缀，业务代码通过 [env.ts](src/config/env.ts) 读取配置。部署时的同源与运行时配置见[客户端与服务端连接规划](../../docs/frontend/client-server-connection-plan.md)。

## 开发入口

- [前端设计](../../docs/frontend/design.md) · [多壳层策略](../../docs/frontend/shell-strategy.md) · [跨应用导航](../../docs/frontend/client-console-navigation-contract.md)
- [开发规范](../../docs/architecture/specifications.md) · [前端技术栈](../../docs/frontend/technical-stack.md) · [共享 UI](../../docs/frontend/ui-library.md) · [HTTP 客户端](../../docs/frontend/http-client.md)
- [Radish.Api](../../src/Radish.Api/) · [Radish.Auth](../../src/Radish.Auth/) · [Radish.Gateway](../../src/Radish.Gateway/)
