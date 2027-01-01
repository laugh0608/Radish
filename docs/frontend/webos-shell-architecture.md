---
maintenance: living
---

# WebOS 应用注册与窗口系统

> 仅供 `/desktop` 兼容维护和[排障](webos-quick-start.md)。正式 Web 接入见[应用集成架构决策](app-integration.md)。

### 3. 应用注册系统

#### 3.1 应用注册表

既有桌面应用在 [AppRegistry.tsx](https://github.com/RadishIntelligence/Radish/blob/dev/frontend/radish.client/src/desktop/AppRegistry.tsx) 注册，名称、图标、组件、窗口类型、默认尺寸、角色与外部地址等字段见 [AppDefinition](https://github.com/RadishIntelligence/Radish/blob/dev/frontend/radish.client/src/desktop/types.ts)。`forum`、`chat`、`shop` 等使用延迟加载的窗口组件。`console` 与 `scalar` 通过[外部地址解析](https://github.com/RadishIntelligence/Radish/blob/dev/frontend/radish.client/src/desktop/externalAppUrl.ts)确定跳转目标。

#### 3.2 权限控制

[appAccess.ts](https://github.com/RadishIntelligence/Radish/blob/dev/frontend/radish.client/src/desktop/appAccess.ts) 将桌面图标可见性与实际打开权限分开。`getVisibleAppsForUser` 筛选图标，`openApp` 打开前再用当前登录态、角色与权限调用 `canAccessApp`。服务端仍独立鉴权。

| 入口 | 图标与打开条件 |
| --- | --- |
| 欢迎、组件库、文档、论坛、排行榜、商城 | 图标可见，游客可打开公开内容 |
| 聊天室、个人主页、萝卜坑、通知中心、等级详情 | 图标可见，游客打开时提示登录 |
| Console | `admin` 或 `system` 角色，或同时具备 `console.access` 和至少一项登记的页面权限 |
| Scalar | 仅 `admin` 或 `system` 角色 |

#### 3.3 桌面继续使用入口

桌面首页当前不再只是应用图标启动器，还承担已登录用户回到工作台后的轻量续接入口：

- **最近应用**：由工作台打开 / 复用应用时写入浏览器本地存储，只记录适合复访的业务应用，并排除欢迎页、组件展示、控制台、API 文档等非业务续接入口。
- **最近浏览**：复用现有浏览记录接口与桌面打开能力，优先让用户回到最近 forum 阅读上下文；forum routePath / targetId 解析优先使用 `postPublicId`，旧 long `postId` 只作为字符串 fallback。
- **我的轻回应**：复用现有轻回应回看接口与帖子跳转能力，帮助用户从桌面回到已参与的社区内容；有 `VoPostPublicId` 时优先用公开标识打开 forum 详情，缺失时再兼容旧 `VoPostId`。

该入口的设计边界是“回到刚才的工作”，不是完整历史中心：当前不提供清空、删除、筛选、跨端同步、混合时间线或新的后端 API。

继续使用入口可以保留旧数据打开能力，但不应把旧 long fallback 暴露成普通用户可见文案：forum 不展示长帖子 ID / 评论 ID 作为标题或说明，docs 的旧 `/wiki/doc/{id}` / `/docs/{id}` 路径与 shop 的旧 `/shop/product/{id}` 路径只用于打开兼容，不作为最近浏览卡片的可读路径展示。

### 4. 窗口系统

#### 4.1 窗口类型

现有注册项使用 `window` 和 `external`。前者在桌面内打开，后者通过新标签页打开并设置 `noopener,noreferrer`。类型声明还包含 `fullscreen` 和 `iframe`，当前注册表未使用这两种类型。

#### 4.2 窗口管理器

[WindowManager.tsx](https://github.com/RadishIntelligence/Radish/blob/dev/frontend/radish.client/src/desktop/WindowManager.tsx) 读取 `openWindows`，跳过最小化项，将其余窗口交给 `DesktopWindow` 渲染。

#### 4.3 窗口状态管理

[windowStore.ts](https://github.com/RadishIntelligence/Radish/blob/dev/frontend/radish.client/src/stores/windowStore.ts) 比较应用 ID 与序列化运行参数。命中已有窗口时聚焦并按需恢复，否则创建窗口。窗口复用判断与[几何持久化键](https://github.com/RadishIntelligence/Radish/blob/dev/frontend/radish.client/src/desktop/windowGeometry.ts)的用途不同。

- 新开窗口会按当前视口与应用默认尺寸自动居中，而不是固定偏移开窗。
- 普通窗口在拖动、缩放、关闭、参数切换和最大化恢复时，都会把“正常态”的位置与尺寸持久化到本地存储。
- 窗口持久化键默认按 `appId` 生成；若窗口携带业务定位参数，则按 `appId + 稳定业务参数` 生成独立记忆位。
- `__navigationKey` 等纯导航刷新参数不会参与持久化键计算，避免通知跳转或内容刷新污染同类窗口布局。
- 历史位置在当前分辨率下越界时，会先做边界压缩后再恢复，确保窗口始终落在可见区域内。
- 桌面窗口状态只表达工作台上下文。公开内容的分享、canonical、sitemap 和 Gateway head snapshot 仍以 `/forum/post/:id`、`/docs/:slug`、`/shop/product/:id` 等真实路径为准。
