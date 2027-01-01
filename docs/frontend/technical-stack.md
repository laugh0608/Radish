---
maintenance: living
---

# 前端技术栈细节

> 本文从 [前端设计文档](/frontend/design) 拆出，承载专题细节；设计入口只保留当前结论、边界和导航。

## 7. 技术栈

依赖与版本以 [client](https://github.com/RadishIntelligence/Radish/blob/dev/frontend/radish.client/package.json)、[Console](https://github.com/RadishIntelligence/Radish/blob/dev/frontend/radish.console/package.json)、[UI](https://github.com/RadishIntelligence/Radish/blob/dev/frontend/radish.ui/package.json) 和 [HTTP](https://github.com/RadishIntelligence/Radish/blob/dev/frontend/radish.http/package.json) 的 workspace 清单为准。

| 层级 | 现行实现 |
| --- | --- |
| 框架与构建 | React 19、TypeScript、Vite（Rolldown） |
| 路由 | client 按路径分派入口，使用 History API 与各模块路由状态。Console 使用 React Router |
| 状态与界面 | client 使用 React 状态、Zustand 和 CSS Modules。两端共享 `@radish/ui` 源码，Ant Design 依赖由 UI 包持有 |
| 旧窗口 | `react-rnd` 承接 WebOS 窗口拖拽与缩放，仅适用于 `/desktop` 兼容路径 |
| 国际化 | i18next、react-i18next |
| 请求与认证 | `@radish/http` 统一 API 调用，Radish.Auth 提供 OIDC 认证 |

### 7.1 HTTP 客户端 (@radish/http)

两端在宿主初始化时配置请求基址、认证、超时和语言。共享包传递 `Accept-Language`，保留 HTTP 状态与 `Code / MessageKey / MessageArguments / MessageInfo / TraceId`。业务分支依据 HTTP 状态、稳定错误码或明确的数据状态，翻译后的消息只用于展示。日志使用各自的 `log` 工具。

初始化、请求示例与 401 处理差异见 [HTTP 客户端指南](http-client.md)。

### 7.2 认证服务

普通浏览器根路径进入 `/discover`，游客可以阅读公开内容。私域访问或受保护操作按入口要求触发登录。Client 的 OIDC 回调由 `src/auth/OidcCallbackPage.tsx` 处理。普通 Web 启用同源会话时使用 `radish-web`，旧 Web 使用 `radish-client`，Console 使用 `radish-console`。跨应用只传受控导航参数，详见[跨应用导航契约](client-console-navigation-contract.md)。

SignalR 连接由现有 Hub 服务选择登录态、令牌提供者及路由。开启普通 Web 同源会话后使用 `/hub/web/`，旧客户端和游客评论各自使用旧端点。[认证服务统一指南](../guide/authentication-service.md#4-websocket-认证集成)

### 7.3 附件与媒体协议

前端当前已经统一采用“`attachmentId` 为真值、URL 运行时解析”的媒体口径：

- 新写入的帖子、评论、Wiki 正文图片 / 文档链接统一保存为 `attachment://{id}`，而不是完整 URL；历史 `/uploads/...` 直链仍需在关闭兼容入口前完成数据盘点与迁移。
- `MarkdownEditor` 与 `RichTextMarkdownEditor` 在上传成功后统一调用 `buildAttachmentMarkdownUrl()` 写回正文。
- `MarkdownRenderer`、论坛富文本工作区、聊天室图片预览等展示链路统一通过 `buildAttachmentAssetUrl()` / `resolveConfiguredMediaUrl()` 解析当前环境下的真实访问地址。
- `AttachmentVo.voUrl` / `voThumbnailUrl`、`StickerVo.voImageUrl` / `voThumbnailUrl`、`ProductVo.voIcon` / `voCoverImage`、`ChannelMessageVo.voImageUrl` / `voImageThumbnailUrl` 都属于运行时派生展示字段，不是前端回写数据库的依据。

推荐模式如下：

```typescript
import {
  buildAttachmentAssetUrl,
  buildAttachmentMarkdownUrl,
  parseAttachmentMarkdownUrl,
} from '@radish/ui';

const markdownUrl = buildAttachmentMarkdownUrl(result.attachmentId, {
  displayVariant: 'thumbnail',
  scalePercent: 60,
});

const parsed = parseAttachmentMarkdownUrl(markdownUrl);
const previewUrl = parsed
  ? buildAttachmentAssetUrl(parsed.attachmentId, parsed.displayVariant)
  : null;
```

这套约束的目标只有一个：前端可以跟随当前 `baseUrl`、Gateway、反向代理与部署域名自然切换，而不会把旧域名硬编码进业务数据。
