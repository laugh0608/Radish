---
maintenance: living
---

# 表情包与 Reaction 系统设计

> Radish 表情包系统（表情选择器 + Reaction 回应）核心设计文档
>
> 2026 年 7 月的实施清单保留当时范围，互动规则见[Reaction 二期](emoji-sticker-reaction-phase2.md)，聊天消息另见[聊天 Reaction](chat-message-reaction-design.md)。
>
> **关联文档**：
> [Console 管理后台实现](./emoji-sticker-console.md) ·
> [UI 视觉与交互规范](./emoji-sticker-ui-spec.md) ·
> [Reaction Phase 2 设计冻结稿](./emoji-sticker-reaction-phase2.md) ·
> [聊天消息 Reaction 设计](./chat-message-reaction-design.md) ·
> [论坛应用功能说明](./forum-features.md) ·
> [文件上传设计](./file-upload-design.md)

---

## 概述

Radish 表情包系统涵盖三层能力：

1. **表情选择器**：发帖/评论时内嵌 Unicode emoji 或官方表情包图片（含 GIF 动图）
2. **Reaction 回应**：对帖子、评论进行多种表情反应；聊天消息复用表情目录与 UI，但使用 Chat 库专属持久状态
3. **管理后台**：管理员在 Console 中维护表情包分组和图片，无用户上传流程

**关键决策**：

- 所有表情包均由管理员在 Console 后台维护，不提供用户自定义上传
- Reaction 支持叠加：同一用户可对同一内容添加多种不同表情（EmojiValue 不同即为独立记录）
- 无审核流程（省去 AuditStatus、StickerAuditList 等复杂度）
- GIF 动图：StickerPicker 展示静止缩略图（第一帧），插入正文后渲染完整 GIF，用于 Reaction 时展示缩略图

## 实现进度快照（2026-07-16）

### 已完成（后端）

- `StickerGroup` / `Sticker` 实体、DTO、Vo 与 Mapperly 映射已落地
- `StickerController` 已完成前台与管理端基础接口：
  - `GetGroups` / `GetGroupDetail` / `RecordUse`
  - 分组 CRUD、单个表情 CRUD
  - `CheckGroupCode` / `CheckStickerCode` / `NormalizeCode`
  - `GetGroupStickers` / `GetAdminGroups`
  - `BatchAddStickers` / `BatchUpdateSort`
- `StickerService` 已接入缓存失效、批量新增、批量排序与 best-effort 缩略图生成（基于 `IFileStorage + IImageProcessor`）
- 已补控制器单元测试与 HTTP 联调示例（`Radish.Api.Tests/HttpTest/Radish.Api.Sticker.http`）
- `Reaction` 实体、服务与 `ReactionController` 已落地，控制器已启用 `[ApiErrorContract]`

### 已完成（Console 第一阶段）

- `radish.console` 已新增表情包管理菜单入口与路由
- 已完成分组管理页面（列表 + 新建/编辑弹窗 + 删除）
- 已完成分组内表情管理基础页面（列表 + 单个新增/编辑 + 删除 + 批量排序保存）
- 已完成 `stickerApi.ts` 管理端 API 封装
- 已完成批量上传四步流（文件选择/上传进度/确认表格/冲突修复重提）
- 已完成分组封面图上传（上传 + 预览 + 清空，替换 URL 手填）

### 已完成（Forum 第一阶段）

- `@radish/ui` 已新增 `StickerPicker` 组件（insert 模式），支持分组 Tab、搜索、`AllowInline` 禁选
- `MarkdownEditor` 已支持 `stickerGroups` / `stickerMap` / `onStickerSelect` 扩展 props
- 发布/编辑入口已接入贴图插入：
  - `PublishPostModal`、`EditPostModal`、`PublishPostForm`
  - `CreateCommentForm`
- 渲染链路已接入 `sticker://`：
  - 帖子正文：`PostDetail` + `MarkdownRenderer`
  - 评论正文：`CommentNode`（保留图片网格 + 灯箱）
- 已接入 `RecordUse` 前端上报（unicode 与 sticker）
- 已新增前端 `sticker` API 与 `useStickerCatalog`（分组缓存 + 映射转换）
- 已接入 `ReactionBar`、`useReactions` 及帖子/评论汇总与 Toggle 链路

### 独立专题与后续阶段

- F4-D 聊天消息 Reaction 已完成 A-D 批并关闭：复用表情目录、`StickerPicker` 与 `ReactionBar`，数据使用 Chat 库专属 `ChatMessageReaction / ChatMessageReactionOperation`，不扩展 Main 库通用 `Reaction`
- Premium 表情商店与用户拥有关系仍属于 Phase 3
- Reaction 既有状态机与验收基线见 [Reaction Phase 2 设计冻结稿](./emoji-sticker-reaction-phase2.md)

---

## 分阶段功能规划

| 模块 | 阶段 | 说明 |
|------|------|------|
| Emoji 选择器升级（MarkdownEditor + 评论框） | Phase 1 | 替换现有 96 个 emoji 简陋选择器，增加分类与搜索 |
| 官方表情包管理（Console CRUD + 批量上传） | Phase 1 | 管理员维护分组和贴图，支持 GIF |
| 帖子/评论内嵌表情包（`sticker://` 语法） | Phase 1 | 写作时插入，渲染时展示 inline 图/GIF |
| Reaction 回应系统（多种叠加，Discord 风格） | Phase 2 | 帖子/评论下方 Reaction 气泡条 |
| 聊天室 Reaction | F4-D（已完成） | 复用表情目录与共享 UI，Chat 库专属状态、operation 和 revision |
| 表情商店 | Phase 3 | `GroupType='Premium'` + 萝卜币购买 |

---

## 数据模型设计

### StickerGroup（表情包分组）

```csharp
/// <summary>表情包分组</summary>
[SugarTable("StickerGroup")]
public class StickerGroup : RootEntityTKey<long>, ITenantEntity, IDeleteFilter
{
    /// <summary>唯一标识，仅 [a-z0-9_]，如 "radish_girl"、"tieba"</summary>
    [SugarColumn(Length = 100, IsNullable = false)]
    public string Code { get; set; }

    /// <summary>显示名称</summary>
    [SugarColumn(Length = 100)]
    public string Name { get; set; }

    [SugarColumn(Length = 500, IsNullable = true)]
    public string? Description { get; set; }

    /// <summary>分组封面附件 Id（显示时再解析封面 URL）</summary>
    [SugarColumn(IsNullable = true)]
    public long? CoverAttachmentId { get; set; }

    public StickerGroupType GroupType { get; set; } = StickerGroupType.Official;

    public bool IsEnabled { get; set; } = true;

    public int Sort { get; set; } = 0;

    // ITenantEntity
    public long TenantId { get; set; }

    // IDeleteFilter
    public bool IsDeleted { get; set; } = false;
    public DateTime? DeletedAt { get; set; }
    public string? DeletedBy { get; set; }
}

public enum StickerGroupType
{
    Official = 1,   // 官方表情包
    Premium  = 2    // 付费表情包（Phase 3 扩展）
}
```

### Sticker（单个表情）

```csharp
/// <summary>单个表情贴图，支持静图（PNG/WebP）和 GIF 动图</summary>
[SugarTable("Sticker")]
public class Sticker : RootEntityTKey<long>, IDeleteFilter
{
    /// <summary>所属分组 FK → StickerGroup</summary>
    public long GroupId { get; set; }

    /// <summary>组内唯一标识，仅 [a-z0-9_]，如 "happy"、"sad_face"</summary>
    [SugarColumn(Length = 100)]
    public string Code { get; set; }

    /// <summary>显示名（鼠标悬浮 tooltip 文本）</summary>
    [SugarColumn(Length = 200)]
    public string Name { get; set; }

    /// <summary>是否为 GIF 动图</summary>
    public bool IsAnimated { get; set; } = false;

    /// <summary>
    /// 是否允许内嵌正文（sticker:// 语法插入 Markdown）。
    /// false 时仅可用于 Reaction，不出现在 StickerPicker 的插入模式中。
    /// </summary>
    public bool AllowInline { get; set; } = true;

    /// <summary>关联附件 ID FK → Attachment（Sticker 资源真值）</summary>
    public long? AttachmentId { get; set; }

    /// <summary>使用次数，插入正文 + Reaction 均累计</summary>
    public int UseCount { get; set; } = 0;

    public int Sort { get; set; } = 0;

    public bool IsEnabled { get; set; } = true;

    // IDeleteFilter
    public bool IsDeleted { get; set; } = false;
    public DateTime? DeletedAt { get; set; }
    public string? DeletedBy { get; set; }
}
```

### Reaction（表情回应记录）

```csharp
/// <summary>
/// 表情回应记录，统一表 + TargetType 鉴别。
/// 仅服务 Main 库中的 Post / Comment；ChatMessage 使用 Chat 库专属实体。
/// 同一用户可对同一目标添加多种不同表情（EmojiValue 不同即为独立行）。
/// 唯一索引：(UserId, TargetType, TargetId, EmojiValue) - 保障幂等性。
/// </summary>
[SugarTable("Reaction")]
public class Reaction : RootEntityTKey<long>, IDeleteFilter
{
    public long UserId { get; set; }

    /// <summary>冗余字段，避免联查</summary>
    [SugarColumn(Length = 100)]
    public string UserName { get; set; }

    /// <summary>"Post" / "Comment"</summary>
    [SugarColumn(Length = 50)]
    public string TargetType { get; set; }

    public long TargetId { get; set; }

    /// <summary>"unicode" / "sticker"</summary>
    [SugarColumn(Length = 20)]
    public string EmojiType { get; set; }

    /// <summary>unicode: "😀" | sticker: "radish_girl/happy"</summary>
    [SugarColumn(Length = 200)]
    public string EmojiValue { get; set; }

    /// <summary>sticker 类型时存储贴图附件快照 Id</summary>
    public long? StickerAttachmentId { get; set; }

    public DateTime CreateTime { get; set; }

    // IDeleteFilter（软删除 = 取消 Reaction）
    public bool IsDeleted { get; set; } = false;
    public DateTime? DeletedAt { get; set; }
    public string? DeletedBy { get; set; }
}
```

### ViewModel

**StickerGroupVo**（含分组内表情列表）：

```csharp
public class StickerGroupVo
{
    public long VoId { get; set; }
    public string VoCode { get; set; }
    public string VoName { get; set; }
    public string? VoDescription { get; set; }
    public long? VoCoverAttachmentId { get; set; }
    public string? VoCoverImageUrl { get; set; }
    public StickerGroupType VoGroupType { get; set; }
    public int VoSort { get; set; }
    public List<StickerVo> VoStickers { get; set; } = new();
}
```

**StickerVo**：

```csharp
public class StickerVo
{
    public long VoId { get; set; }
    public long? VoAttachmentId { get; set; }
    public string VoCode { get; set; }
    public string VoName { get; set; }
    public string VoImageUrl { get; set; }
    public string? VoThumbnailUrl { get; set; }
    public bool VoIsAnimated { get; set; }
    public bool VoAllowInline { get; set; }
    public int VoUseCount { get; set; }
}
```

**ReactionSummaryVo**（聚合结果，由 Service 手动组装，非实体直接映射）：

```csharp
public class ReactionSummaryVo
{
    public string VoEmojiType { get; set; }      // "unicode" / "sticker"
    public string VoEmojiValue { get; set; }     // "😀" / "radish_girl/happy"
    public int VoCount { get; set; }             // 反应总数
    public bool VoIsReacted { get; set; }        // 当前登录用户是否已反应
    public string? VoThumbnailUrl { get; set; }  // sticker 时有值，运行时由 StickerAttachmentId 派生
}
```

**Mapperly 策略**：

| 映射 | 策略 | 原因 |
|------|------|------|
| `StickerGroup → StickerGroupVo` | `RecognizeDestinationPrefixes("Vo")` 自动映射 | 字段名对应，仅前缀差异 |
| `Sticker → StickerVo` | `RecognizeDestinationPrefixes("Vo")` 自动映射 | 同上 |
| `ReactionSummaryVo` | Service 手动组装 | 聚合查询结果，非实体直接映射 |

---

## 图片规格约束

### 上传限制

- Console 使用共享图片白名单：JPEG、PNG、GIF、BMP、WebP、ICO；当前图片上限统一为 5MB。
- 分组封面由 Ant `Upload.customRequest` 调用 `uploadAttachmentImage(..., { businessType: 'StickerCover' })`；表情图片使用 `Sticker`。
- `StickerService` 在附件缺少缩略图时尝试生成 96 × 96 JPEG。该步骤为 best-effort，失败记录告警但不阻断实体写入。
- `Sticker` 只保存 `AttachmentId`；原图和缩略图 URL 在返回 Vo 时由附件路径解析。

### Code 命名规范

`StickerGroup.Code` 和 `Sticker.Code` 遵循统一规则：

- **字符集**：仅允许 `[a-z0-9_]`（小写字母、数字、下划线）
- **长度**：1–100 字符
- **禁止**：空格、连字符、大写字母、特殊字符
- **唯一性**：`Sticker.Code` 在同一 `GroupId` 内唯一（数据库唯一索引保障）
- **文件名清洗规则**（批量上传时自动提取）：
  1. 去掉文件扩展名：`happy_face.png` → `happy_face`
  2. 转全小写：`HappyFace` → `happyface`
  3. 空格/连字符/点替换为 `_`：`happy-face 2` → `happy_face_2`
  4. 去除非 `[a-z0-9_]` 字符：`héllo!` → `hllo`
  5. 合并连续下划线：`happy__face` → `happy_face`
  6. 截断至 100 字符
  7. 若清洗结果为空，使用上传序号作为 fallback：`sticker_001`

> 清洗逻辑在后端 `StickerService.NormalizeCode()` 中实现，前端仅做格式提示，不做清洗。

### 软删除与唯一性策略（补充）

为避免历史 `sticker://` 引用歧义，`Code` 采用“软删除后不可复用”策略：

- `StickerGroup.Code`：同一 `TenantId` 下全局唯一，软删除后仍保留占位，不允许新建同 Code 分组
- `Sticker.Code`：同一 `GroupId` 下唯一，软删除后不允许新建同 Code 表情
- 需要“恢复旧表情”时，优先使用 `Restore` 而非“删后重建”

`Reaction` 的软删除为“取消回应”语义，唯一键 `(UserId, TargetType, TargetId, EmojiValue)` 与软删除配合规则如下：

- 已存在且 `IsDeleted=true`：`Toggle` 时恢复该行并更新审计字段
- 不存在：新建
- 已存在且 `IsDeleted=false`：`Toggle` 时软删除

> 这样可以保证同一用户同一目标同一表情始终复用同一业务行，避免重复记录和并发抖动。

---

## 内嵌表情包语法

### 格式规范

- **Unicode emoji**：直接插入字符，如 `😀`（编辑器/评论框原生支持）
- **官方表情包**：标准 Markdown img 语法，`sticker://` 协议

```markdown
![表情名](sticker://pack_code/sticker_code)

示例：
![开心](sticker://radish_girl/happy)
![惊讶](sticker://tieba/surprised)
```

### 为何选择 `sticker://` 协议

- 复用标准 Markdown img 语法，编辑器无需特殊 parser
- 与现有 `#radish:` URL 元数据机制一致，`MarkdownRenderer` 扩展点明确
- 降级友好：不支持此协议的渲染器显示 alt 文本而非破损图标
- 与 Unicode emoji 字符并存，无冲突

### MarkdownRenderer 扩展

```typescript
interface MarkdownRendererProps {
  content: string;
  // 当前实现：上层已归一化后的映射，key = `${groupCode}/${stickerCode}`
  stickerMap?: Record<string, {
    imageUrl: string;
    thumbnailUrl?: string | null;
    name?: string | null;
  }>;
}
```

> 上述 `imageUrl` / `thumbnailUrl` 都是 `StickerVo` 的运行时展示字段，实际业务真值仍然是 `AttachmentId`。

渲染行为：
- `sticker://` 图片**不触发灯箱**（与普通图片区分），阻止 click 冒泡至灯箱逻辑
- 先按 `groupCode/stickerCode` 查 `stickerMap`，命中则使用 `imageUrl`
- 未命中时回退读取 `sticker://...#radish:image=...&thumbnail=...` 元数据
- 两者都不可用时降级为文本占位（`:{groupCode}/{stickerCode}:`）
- 显示尺寸规范见 [UI 规范文档](./emoji-sticker-ui-spec.md)

### 历史内容兼容策略（补充）

当前实现采用“双通道兜底”：

- 写入时：插入 `sticker://group/code#radish:image=...&thumbnail=...`
- 渲染时：优先查 `stickerMap`，未命中再走 hash fallback
- 两者都不可用时：降级文本占位，不显示破损图

后续可演进（可选）：

- 新增“渲染专用解析”接口（如 `BatchResolve`），支持按 `packCode/stickerCode` 批量解析
- 帖子/评论页渲染时先走本地 `stickerMap`，未命中再走解析接口补齐
- 解析结果可按 `pack/sticker` 做短 TTL 缓存，避免重复查库

---

## API 设计

### StickerController

| 方法 | 路由 | 权限 | 说明 |
|------|------|------|------|
| GET | `/api/v1/Sticker/GetGroups` | AllowAnonymous | 获取所有启用分组（含各组表情），走缓存 |
| GET | `/api/v1/Sticker/GetAdminGroups` | System/Admin | 获取管理端分组列表（含禁用分组） |
| GET | `/api/v1/Sticker/GetGroupDetail/{code}` | AllowAnonymous | 单个分组详情 |
| POST | `/api/v1/Sticker/RecordUse` | 登录 | 记录表情使用次数（UseCount++）|
| POST | `/api/v1/Sticker/CreateGroup` | System/Admin | 创建分组 |
| PUT | `/api/v1/Sticker/UpdateGroup/{id}` | System/Admin | 编辑分组（自动失效缓存） |
| PUT | `/api/v1/Sticker/UpdateGroupStatus/{id}` | System/Admin | 独立更新分组启停状态（自动失效缓存） |
| DELETE | `/api/v1/Sticker/DeleteGroup/{id}` | System/Admin | 软删除分组（自动失效缓存） |
| POST | `/api/v1/Sticker/AddSticker` | System/Admin | 单个新增表情 |
| POST | `/api/v1/Sticker/BatchAddStickers` | System/Admin | 批量新增表情（含 Code/Name 确认，见 Console 文档） |
| PUT | `/api/v1/Sticker/BatchUpdateSort` | System/Admin | 批量更新表情排序 |
| PUT | `/api/v1/Sticker/UpdateSticker/{id}` | System/Admin | 编辑表情（自动失效缓存） |
| DELETE | `/api/v1/Sticker/DeleteSticker/{id}` | System/Admin | 软删除表情（自动失效缓存） |
| GET | `/api/v1/Sticker/CheckGroupCode?code=xxx` | System/Admin | 分组编码预检 |
| GET | `/api/v1/Sticker/CheckStickerCode?groupId=&code=xxx` | System/Admin | 组内表情编码预检 |
| GET | `/api/v1/Sticker/NormalizeCode?filename=xxx` | System/Admin | 文件名编码清洗预览 |
| GET | `/api/v1/Sticker/GetGroupStickers/{groupId}` | System/Admin | 管理端获取分组内表情（含禁用） |

### ReactionController

| 方法 | 路由 | 权限 | 说明 |
|------|------|------|------|
| GET | `/api/v1/Reaction/GetSummary` | AllowAnonymous | 单目标 Reaction 汇总（`targetType` + `targetId` 查询参数） |
| POST | `/api/v1/Reaction/BatchGetSummary` | AllowAnonymous | 批量获取多目标汇总（评论树场景，单次上限 100 条） |
| POST | `/api/v1/Reaction/Toggle` | 登录 | 添加/取消 Reaction，返回最新汇总 |

**Toggle 请求体**：

```typescript
interface ToggleReactionRequest {
  targetType: 'Post' | 'Comment';
  targetId: string;
  emojiType: 'unicode' | 'sticker';
  emojiValue: string;       // "😀" 或 "radish_girl/happy"
}
```

**Toggle 响应**：返回该目标的最新 `ReactionSummaryVo[]`，前端直接替换本地状态，无需二次请求。

> `sticker` 类型的缩略图由后端根据 `emojiValue` 反查 `Sticker` 生成，避免信任前端传入 URL。

**Reaction 上限约束**：

| 约束项 | 限制值 | 说明 |
|--------|--------|------|
| 单条内容最多展示 Reaction 种类 | 20 种 | 超出时 `GetSummary` 仍返回全部，前端折叠展示 |
| 单用户对同一内容最多添加 Reaction 种类 | 10 种 | Service 层校验，超出返回 400 |
| `BatchGetSummary` 单次最大目标数 | 100 条 | 防止评论树过深导致查询超时 |

### Toggle 服务端并发与幂等流程（补充）

`Toggle` 需在事务内执行，推荐流程：

1. 校验 `targetType` 白名单、`emojiType` 合法性、目标是否存在
2. 若 `emojiType='sticker'`，按 `emojiValue` 反查表情并校验 `IsEnabled`
3. 查询 `(UserId, TargetType, TargetId, EmojiValue)`（包含软删除）
4. 按状态执行“恢复 / 软删除 / 新建”
5. 提交事务；若触发唯一索引冲突，执行一次短重试
6. 聚合返回最新 `ReactionSummaryVo[]`

这样可覆盖“同端双击”“多端同时点击”等并发场景。

### 当前错误传输边界

- `ReactionController` 已标注 `[ApiErrorContract]`，失败响应会同步为真实 HTTP 状态并补 `traceId`。控制器已写入
  `code` 时过滤器不会再推导 `messageKey`，因此现有 `InvalidArgument`、`StickerNotAvailable`、
  `ReactionLimitExceeded` 等响应仍可能缺少本地化键。
- `StickerController` 已标注 `[ApiErrorContract]`，有效的 `MessageModel.statusCode` 同步为真实 HTTP 状态，失败补 `traceId`；仅在 `code` 缺失时过滤器补默认 code / messageKey。已有 code 不保证同时具有本地化键，认证 / 权限拦截继续为 401 / 403。
- Console 的 `stickerApi.ts` 已使用 `@radish/http` 与 `createApiResponseError`；批量详情入口保留结构化响应用于行级反馈。前端按 code / statusCode / traceId 处理，不按 messageInfo 文案分支；不能再把真实 HTTP / 共享错误解析整体列为 F3-C9 待迁移。

### 管理写入与运行日志边界

- CreateGroup / AddSticker / BatchAddStickers / BatchUpdateSort 用专用异常子类区分明确拒绝与依赖故障；明确拒绝与成功保持安静。其他被消费的 ArgumentException / InvalidOperationException 在原响应成功构造后输出 `sticker.request_failed`，不带异常原文或表情 / 附件身份。
- 保留既有状态映射，包括单表情目标缺失仍归 409、批量 InvalidOperationException 归 404、排序实际写入不足归 409；这些映射没有因日志治理而重新设计。
- 批量附件构建逐项失败在失败结果构造后输出 `sticker.batch_item_failed` Error，继续后续项；有失败项不插入 Sticker，但此前附件更新可能随正常返回提交，文件副作用不随数据库回滚自动撤销。创建分组 / 单表情没有事务，批量保存 / 排序沿用原事务。
- 缩略图失败在流释放后输出 `sticker.thumbnail_failed` Warning，缓存读 / 写 / 失效输出对应安全 Warning；不输出缓存键、附件路径或异常原文。空路径、不存在文件或下载 null 仍可能静默跳过，存储把故障折叠为 false / null 的行为保持。
- 日志仅描述该消费或降级阶段，不证明业务事务提交。完整规则与 SQLite 验证限制见[事件契约第 49 节](./unified-logging-contract.md)及[本批记录](../records/unified-logging-l2-sticker-controller-2026-10-07.md)。

### 高频接口限流建议（补充）

| 接口 | 维度 | 建议阈值 | 说明 |
|------|------|----------|------|
| `POST /Sticker/RecordUse` | UserId + IP | 60 次/分钟 | 防止刷热度 |
| `POST /Reaction/Toggle` | UserId + TargetId | 20 次/分钟 | 防止快速抖动 |
| `POST /Reaction/BatchGetSummary` | IP | 30 次/分钟 | 防止批量拉取滥用 |

### API DTO 与响应示例（联调补充）

为避免前后端联调歧义，以下示例统一基于后端 `MessageModel<T>`（前端经 `@radish/http` 解析为 `ParsedApiResponse<T>`）。

**统一响应壳（后端原始）**：

```typescript
interface MessageModel<T> {
  isSuccess: boolean;
  statusCode: number;
  messageInfo: string;
  messageInfoDev?: string;
  responseData?: T;
  code?: string;
  messageKey?: string;
  messageArguments?: unknown[];
  traceId?: string;
}
```

**前端解析后（`apiGet/apiPost` 返回）**：

```typescript
interface ParsedApiResponse<T> {
  ok: boolean;
  data?: T;
  message?: string;
  messageInfo?: string;
  messageKey?: string;
  messageArguments?: unknown[];
  code?: string;
  statusCode?: number;
  httpStatus?: number;
  traceId?: string;
}
```

**核心 DTO（建议）**：

```typescript
interface GetStickerGroupsResponse {
  voId: string;
  voCode: string;
  voName: string;
  voDescription?: string;
  voCoverAttachmentId?: string;
  voCoverImageUrl?: string;
  voGroupType: 1 | 2; // 1=Official, 2=Premium
  voSort: number;
  voStickers: Array<{
    voId: string;
    voAttachmentId?: string;
    voCode: string;
    voName: string;
    voImageUrl: string;
    voThumbnailUrl?: string;
    voIsAnimated: boolean;
    voAllowInline: boolean;
    voUseCount: number;
  }>;
}

interface RecordStickerUseRequest {
  emojiType: 'unicode' | 'sticker';
  emojiValue: string; // "😀" 或 "radish_girl/happy"
}

interface BatchGetReactionSummaryRequest {
  targetType: 'Post' | 'Comment';
  targetIds: string[]; // <= 100
}

type BatchGetReactionSummaryResponse = Record<string, ReactionSummaryVo[]>;
// key 为 targetId 字符串，如 { "123": [...], "124": [...] }
```

**请求示例：`POST /api/v1/Sticker/RecordUse`**：

```json
{
  "emojiType": "sticker",
  "emojiValue": "radish_girl/happy"
}
```

**成功响应示例：`GET /api/v1/Sticker/GetGroups`**：

```json
{
  "isSuccess": true,
  "statusCode": 200,
  "messageInfo": "ok",
  "responseData": [
    {
      "voId": "1",
      "voCode": "radish_girl",
      "voName": "萝卜娘",
      "voCoverAttachmentId": "501",
      "voCoverImageUrl": "/_assets/attachments/501",
      "voGroupType": 1,
      "voSort": 10,
      "voStickers": [
        {
          "voId": "1001",
          "voAttachmentId": "9001",
          "voCode": "happy",
          "voName": "开心",
          "voImageUrl": "/_assets/attachments/9001",
          "voThumbnailUrl": "/_assets/attachments/9001/thumbnail",
          "voIsAnimated": true,
          "voAllowInline": true,
          "voUseCount": 321
        }
      ]
    }
  ]
}
```

**成功响应示例：`POST /api/v1/Reaction/BatchGetSummary`**：

```json
{
  "isSuccess": true,
  "statusCode": 200,
  "messageInfo": "ok",
  "responseData": {
    "101": [
      {
        "voEmojiType": "unicode",
        "voEmojiValue": "😀",
        "voCount": 2,
        "voIsReacted": false,
        "voThumbnailUrl": null
      }
    ],
    "102": [
      {
        "voEmojiType": "sticker",
        "voEmojiValue": "radish_girl/happy",
        "voCount": 5,
        "voIsReacted": true,
        "voThumbnailUrl": "/_assets/attachments/9001/thumbnail"
      }
    ]
  }
}
```

**成功响应示例：`POST /api/v1/Reaction/Toggle`**：

```json
{
  "isSuccess": true,
  "statusCode": 200,
  "messageInfo": "操作成功",
  "responseData": [
    {
      "voEmojiType": "unicode",
      "voEmojiValue": "😀",
      "voCount": 12,
      "voIsReacted": true,
      "voThumbnailUrl": null
    },
    {
      "voEmojiType": "sticker",
      "voEmojiValue": "radish_girl/happy",
      "voCount": 7,
      "voIsReacted": false,
      "voThumbnailUrl": "/_assets/attachments/9001/thumbnail"
    }
  ]
}
```

Reaction 领域失败以真实 HTTP 状态返回，并保留 `MessageModel` 壳；前端按 `code / statusCode / traceId`
处理，不匹配 `messageInfo` 文案。现有业务 `code` 未必伴随 `messageKey`，缺失键的细化仍按具体入口治理。

---

## 缓存策略

`GetGroups` 是整个选择器的基础数据，属于高频只读、低变更接口，适合 Redis 缓存。

| 缓存键 | 内容 | TTL | 失效触发 |
|--------|------|-----|---------|
| `sticker:groups:{tenantId}` | `StickerGroupVo[]`（含所有表情） | 30 分钟 | 任意 Admin 写操作（CreateGroup / UpdateGroup / UpdateGroupStatus / DeleteGroup / BatchAddStickers / BatchUpdateSort / UpdateSticker / DeleteSticker） |

**实现位置**：`StickerService.GetGroupsAsync()` 中先查缓存，未命中再查库并写入。写操作方法末尾调用 `cache.RemoveAsync($"sticker:groups:{tenantId}")` 主动失效。

### Phase 3 缓存演进预留（Premium）

Phase 3 引入 `VoIsOwned` 后，避免将“用户态”塞入当前公共缓存：

- 保持 `sticker:groups:{tenantId}` 作为公共基础数据缓存（分组 + 贴图静态信息）
- 新增 `user:sticker:owned:{tenantId}:{userId}` 记录已购分组 ID 列表
- `GetGroups` 组装响应时进行“公共数据 + 用户拥有关系”叠加，降低缓存基数
- 购买/退款时仅失效用户态缓存，不失效全局分组缓存

---

## 数据库索引建议

| 表 | 索引 | 用途 |
|----|------|------|
| `StickerGroup` | `(TenantId, Code)` 唯一索引 | 防重复，快速按 Code 查找 |
| `Sticker` | `(GroupId, Code)` 唯一索引 | 防重复，快速按 Code 查找 |
| `Reaction` | `(UserId, TargetType, TargetId, EmojiValue)` 唯一索引 | 幂等保障，防止同一用户重复添加相同表情 |
| `Reaction` | `(TargetType, TargetId, IsDeleted)` 联合索引 | 快速聚合查询单目标所有 Reaction |

> 说明：`StickerGroup.Code` / `Sticker.Code` 的唯一性默认覆盖软删除记录，保持历史 `sticker://` 地址稳定。

---

## 扩展性设计

### F4-D：聊天室 Reaction（已完成）

聊天消息与 Main 库帖子 / 评论的内容归属、ACL、撤回、租户和事务边界不同，因此不扩展通用 `ReactionController`。当前实现：

1. `ChannelMessageReactionController` 与 Chat Service / Repository 负责读取和 desired-state 写入。
2. `ChatMessageReaction / ChatMessageReactionOperation` 与消息同处 Chat 库，维护幂等、revision、容量和保留策略。
3. `ChatHub.MessageReactionsChanged` 广播权威完整状态，前端按 revision 合并。
4. 聊天气泡复用共享 `ReactionBar`、`StickerPicker` 和表情目录，不复制 UI 与素材协议。

长期契约、权限矩阵和验证边界以 [聊天消息 Reaction 设计](./chat-message-reaction-design.md) 为准。

### Phase 3：表情商店

1. 新增 `GroupType = 'Premium'` 分组
2. 新增 `UserStickerGroup` 实体（记录购买记录：用户ID、分组ID、购买时间、萝卜币消耗）
3. 复用萝卜币支付体系，付费后解锁对应分组
4. `GetGroups` 接口增加 `VoIsOwned` 字段标记用户已购分组

### UseCount 热度统计

`Sticker.UseCount` 在以下场景自增：
- 插入正文（`RecordUse` 接口）
- 用于 Reaction（`Toggle` 接口，仅 sticker 类型）

可基于此实现 Phase 3 "热门表情"快捷入口（`StickerPicker` 首屏展示 Top N）。

---

## 分阶段实现路线图

| 阶段 | 内容 | 后端范围 | 前端范围 |
|------|------|----------|----------|
| **Phase 1** 核心能力 | StickerGroup/Sticker 实体 + Console 管理 + StickerPicker 组件 + MarkdownEditor/评论框集成 + `sticker://` 渲染 | 2 个实体、2 个 Service、1 个 Controller | 2 个新组件；修改 MarkdownEditor、MarkdownRenderer、CreateCommentForm |
| **Phase 2** Reaction 系统 | Reaction 实体 + ReactionController + ReactionBar 组件 + PostDetail/CommentNode 集成 | 1 个实体、1 个 Service、1 个 Controller | 1 个新组件；修改 PostDetail、CommentNode |
| **F4-D** 聊天 Reaction | Chat 专属状态、幂等 operation、revision、Hub 与正式 Web / WebOS | Chat 库 2 个实体、专属 Service / Repository / Controller | 复用 ReactionBar；新增 Chat Hook、Store 与 Hub 合并 |
| **Phase 3** 扩展 | 表情商店、UseCount 排行 | 按需，不影响既有 Forum / Chat 权威边界 | 按需 |

## Phase 1 任务拆分与验收标准（补充）

| 子任务 | 主要内容 | 验收标准 |
|------|------|------|
| 后端实体与接口 | `StickerGroup/Sticker` + 管理端 API + `RecordUse` | `Radish.Api.Tests/HttpTest/Radish.Api.Sticker.http` 可完整走通 CRUD/批量上传/记录使用；软删除与唯一性规则生效 |
| 渲染链路 | `sticker://` 解析、历史兼容降级、MarkdownRenderer 接入 | 历史帖子在分组禁用后仍正常显示；资源失效时显示占位文本不破版 |
| Console 管理页 | 分组管理、批量上传确认、冲突修正重提 | 批量上传 50 张内流程可完成，冲突行高亮可修复后再次提交 |
| UI 组件 | `StickerPicker`（insert/reaction 模式） | Markdown 编辑器与评论框都可插入；`AllowInline=false` 在插入模式禁用 |
| 性能与稳定性 | 缓存、限流、并发冲突重试 | `GetGroups` 命中缓存；`Toggle` 快速双击无脏数据；高频接口触发限流返回明确错误码 |

## 实现落地文件清单（补充）

以下为建议落地位置，便于直接拆工单：

### 后端（Phase 1 + Phase 2）

| 目标 | 文件（建议） | 说明 |
|------|--------------|------|
| 实体 | `Radish.Model/StickerGroup.cs` | 新增分组实体（`ITenantEntity + IDeleteFilter`） |
| 实体 | `Radish.Model/Sticker.cs` | 贴图实体（`AttachmentId` / `AllowInline` / `IsAnimated`） |
| 实体（Phase 2） | `Radish.Model/Reaction.cs` | 新增回应实体 |
| ViewModel | `Radish.Model/ViewModels/StickerGroupVo.cs` | 含 `VoStickers` |
| ViewModel | `Radish.Model/ViewModels/StickerVo.cs` | Sticker 输出模型 |
| ViewModel | `Radish.Model/ViewModels/ReactionSummaryVo.cs` | 聚合输出模型 |
| Service 接口 | `Radish.IService/IStickerService.cs` | GetGroups/RecordUse/Admin CRUD |
| Service 接口（Phase 2） | `Radish.IService/IReactionService.cs` | Summary/BatchSummary/Toggle |
| Service 实现 | `Radish.Service/StickerService.cs` | 缓存、清洗、批量入库 |
| Service 实现（Phase 2） | `Radish.Service/ReactionService.cs` | 事务 + 并发幂等 |
| Controller | `Radish.Api/Controllers/StickerController.cs` | Public + Admin 接口 |
| Controller（Phase 2） | `Radish.Api/Controllers/ReactionController.cs` | 汇总与 Toggle |
| Mapperly | `Radish.Service/Mapping/ForumMapper.cs` | 增加 Sticker 相关映射 |
| 示例请求 | `Radish.Api.Tests/HttpTest/Radish.Api.Sticker.http` | 已新增表情包接口联调样例 |

### 前端（`@radish/ui` + `radish.client` + `radish.console`）

| 目标 | 文件（建议） | 说明 |
|------|--------------|------|
| 组件 | `Frontend/radish.ui/src/components/StickerPicker/StickerPicker.tsx` | Picker 容器 |
| 组件 | `Frontend/radish.ui/src/components/StickerPicker/EmojiTab.tsx` | Emoji 分类网格 |
| 组件 | `Frontend/radish.ui/src/components/StickerPicker/StickerTab.tsx` | Sticker 网格 |
| 组件 | `Frontend/radish.ui/src/components/ReactionBar/ReactionBar.tsx` | 气泡条（Phase 2） |
| 组件 | `Frontend/radish.ui/src/components/ReactionBar/ReactionPickerPopover.tsx` | 快速选择器（Phase 2） |
| 渲染扩展 | `Frontend/radish.ui/src/components/MarkdownRenderer/MarkdownRenderer.tsx` | `sticker://` 渲染 |
| 编辑器接入 | `Frontend/radish.ui/src/components/MarkdownEditor/MarkdownEditor.tsx` | 插入模式接入 |
| Forum 集成 | `Frontend/radish.client/src/apps/forum/components/CreateCommentForm.tsx` | 评论框接入 |
| Forum 集成（Phase 2） | `Frontend/radish.client/src/apps/forum/components/PostDetail.tsx` | ReactionBar 接入 |
| Forum 集成（Phase 2） | `Frontend/radish.client/src/apps/forum/components/CommentNode.tsx` | ReactionBar 接入 |
| API | `Frontend/radish.client/src/api/sticker.ts` | getGroups/recordUse |
| API（Phase 2） | `Frontend/radish.client/src/api/reaction.ts` | summary/toggle |
| Console 页面 | `Frontend/radish.console/src/pages/Stickers/` | 管理后台页面 |

## 联调顺序建议（补充）

推荐按照“先静态资源，再交互，再并发”的顺序：

1. 后端落地 `StickerGroup/Sticker` 实体、基础 Admin CRUD、`GetGroups`
2. Console 先做分组 CRUD + 单图上传，确认基础链路
3. 完成 `BatchAddStickers` 与冲突修正重提
4. `@radish/ui` 完成 `StickerPicker`，先打通插入模式
5. `MarkdownRenderer` 接入 `sticker://` 与历史降级逻辑
6. Forum 发帖/评论接入并验证 `RecordUse`
7. 复核 `Reaction`（`GetSummary/BatchGetSummary/Toggle`）的真实 HTTP 与并发状态
8. 最后做并发压测、限流验证、缓存命中验证

## 测试与回归清单（补充）

### 后端测试

- `NormalizeCode`：覆盖中文/重音字符/空串/超长/纯符号文件名
- `BatchAddStickers`：成功、部分冲突、附件校验/实体构建失败在插入前返回、数据库异常事务回滚
- 缩略图：best-effort 失败只记录告警，不产生 `voFailedItems` 或整批失败
- `Toggle`：新增、取消、恢复、并发双击、唯一键冲突重试
- 缓存：`GetGroups` 命中/失效路径正确
- 权限：Admin 接口仅 `System/Admin` 可访问

### 前端测试

- StickerPicker：Tab 切换、搜索、插入、禁用态、键盘导航、移动端点击
- MarkdownRenderer：`sticker://` 正常渲染、异常地址降级显示
- ReactionBar：乐观更新、失败回滚、折叠/展开、上限禁用
- Console：批量上传流程、冲突行高亮、失败重试、排序回滚

### 回归重点

- 不影响现有图片灯箱与普通 Markdown 图片渲染
- 不影响评论发布/编辑历史/通知等既有论坛链路
- 大量表情数据（>200）时滚动流畅，无明显卡顿

## 上线与观测要点（补充）

- 日志：正常成功与明确冲突保持安静；附件构建、被消费依赖故障和缩略图 / 缓存降级按已登记安全事件记录，不输出逐项身份或原始失败文案
- 监控：关注 `Toggle` 的 400/409 比例和 `BatchGetSummary` 响应耗时
- 告警：关注附件构建失败分布与缩略图生成告警，二者不得混为同一失败语义
- 回滚：保留 `sticker://` 文本降级策略，保证即使服务异常页面也不破版

---

## 参考文件

| 文件 | 参考用途 |
|------|----------|
| `Radish.Model/Models/Attachment.cs` | 实体字段规范、IDeleteFilter 实现模式 |
| `Radish.Service/Mapping/ForumMapper.cs` | Mapperly 映射编写方式 |
| `Frontend/radish.ui/src/components/MarkdownEditor/MarkdownEditor.tsx` | 替换内嵌 emoji 选择器 |
| `Frontend/radish.ui/src/components/MarkdownRenderer/MarkdownRenderer.tsx` | 扩展 `sticker://` 协议渲染逻辑 |
| `Frontend/radish.client/src/apps/forum/components/CreateCommentForm.tsx` | 集成 StickerPicker，复用 `insertTextAtCursor` |
| `Frontend/radish.client/src/apps/forum/components/PostDetail.tsx` | Phase 2：集成 ReactionBar |
| `Frontend/radish.client/src/apps/forum/components/CommentNode.tsx` | Phase 2：集成 ReactionBar |
