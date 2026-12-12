# 论坛帖子/评论编辑历史设计与实现

> Radish 论坛编辑历史能力专题文档
>
> **版本**: v26.7.1
>
> **最后更新**: 2026.08.10

> **后续权威口径**：F4-M 已将“可恢复版本”从本页的编辑差异记录中分离，完整 Revision、CAS、旧历史兼容与作者恢复统一以 [论坛内容版本完整性与作者恢复](/features/forum-content-version-recovery-design) 为准。本页继续说明 F4-M 前 `PostEditHistory / CommentEditHistory` 的兼容行为，不再作为恢复实现依据。

---

## 概述

论坛编辑历史用于解决“内容被多次修改后不可追溯”的问题，支持：

- **帖子编辑历史**：记录每次编辑前后标题与内容。
- **评论编辑历史**：记录每次编辑前后内容。
- **配置化限制**：通过后端配置控制编辑次数上限、历史写入次数、历史保留上限。
- **管理员覆盖**：普通用户达到上限后禁止继续编辑，管理员可按配置绕过。

该能力首期仅提供“记录 + 查询”，**不提供版本恢复**。F4-M 后新编辑的版本真相迁入独立 Revision；旧历史只保留兼容证据。

`2026-06-20` 补充：论坛发布、评论、回答和编辑重试语义已进入 [论坛内容发布可靠性与编辑历史治理](/guide/forum-content-write-reliability-governance)。本页继续作为 `PostEditHistory` / `CommentEditHistory` 的功能说明；提交意图去重、短窗口内容指纹和频率限制以治理专题为准。

`2026-06-21` 补充：Flutter 首批已承接作者帖子正文编辑和作者根评论编辑，失败重试分别复用 `forum-post-edit:` 与 `forum-comment-edit:` 提交意图 key；子评论编辑、回答编辑和完整编辑器仍后置评审。

`2026-08-10` 的 R2-A02 代表设计已确认下一轮统一差异表达：版本弹层默认比较相邻的 `vN-1 → vN`，并允许切换为“选中版本 → 当前版本”；PC 使用修改前 / 修改后并排差异，Mobile 使用单列 unified diff。帖子除标题和正文外还比较分类、标签、封面与附件；评论沿用同一弹层但只比较正文，不新增独立画板或扩大受权全文读取。

---

## 核心规则

### 1. 普通用户编辑权限

- 帖子：作者本人可编辑，受“最大编辑次数”限制。
- 评论：作者本人可编辑，受“编辑时间窗口 + 最大编辑次数”限制。
- 评论窗口从创建时刻起算，默认 5 分钟。用 `TimeProvider` 读取一次 UTC 时刻，经过时间恰好等于 `Comment.EditWindowMinutes` 时仍可编辑，超过才拒绝。成功更新的 `ModifyTime` 使用同一时刻。按[时间语义](../guide/time-semantics.md)处理创建时间，SQLite 返回的 `Unspecified` 视为 UTC，只有 `Local` 需要转换。

### 2. 管理员编辑权限

- 角色为 `Admin` 或 `System` 的用户可编辑他人帖子/评论。
- 是否绕过次数与时间窗口，由 `ForumEditHistory.AdminOverride` 决定。

### 3. 历史写入与裁剪

- 每次成功编辑后，按配置决定是否写入历史。
- 单条帖子/评论历史超过上限时，删除最旧记录，仅保留最近 N 条。
- 编辑前后内容没有变化时直接返回业务提示，不写历史，不递增 `EditCount`。
- 同一 `ClientSubmissionId` 的成功编辑重试返回既有编辑结果，不写第二条历史。
- 同一 `ClientSubmissionId` 但请求摘要不同视为冲突，不覆盖内容。

---

## 配置设计

配置文件：`Radish.Api/appsettings.json`

```json
"ForumEditHistory": {
  "Enable": true,
  "Post": {
    "EnableHistory": true,
    "HistorySaveEditCount": 10,
    "MaxEditCount": 20,
    "MaxHistoryRecords": 20
  },
  "Comment": {
    "EnableHistory": true,
    "HistorySaveEditCount": 5,
    "MaxEditCount": 10,
    "MaxHistoryRecords": 10,
    "EditWindowMinutes": 5
  },
  "AdminOverride": {
    "BypassEditCountLimit": true,
    "BypassCommentEditWindow": true
  }
}
```

字段说明：

- `Enable`：总开关。
- `HistorySaveEditCount`：最多前 N 次编辑写入历史（超过后仍可编辑，但不新增历史）。
- `MaxEditCount`：普通用户最多可编辑次数。
- `MaxHistoryRecords`：单条内容最多保留历史条数。
- `EditWindowMinutes`：评论编辑时间窗（普通用户）。

---

## 数据模型

### PostEditHistory

位置：`Radish.Model/PostEditHistory.cs`

关键字段：

- `PostId`：帖子 Id
- `EditSequence`：编辑序号
- `OldTitle` / `NewTitle`
- `OldContent` / `NewContent`
- `EditorId` / `EditorName`
- `EditedAt`
- `TenantId`

### CommentEditHistory

位置：`Radish.Model/CommentEditHistory.cs`

关键字段：

- `CommentId`：评论 Id
- `PostId`：冗余帖子 Id
- `EditSequence`
- `OldContent` / `NewContent`
- `EditorId` / `EditorName`
- `EditedAt`
- `TenantId`

### 编辑次数统计

- `Post.EditCount` 与 `Comment.EditCount` 用于独立统计总编辑次数。
- `MaxEditCount` 校验优先依赖 `EditCount`，不依赖历史条数，避免“历史写入次数较小导致次数失真”。

### 数据初始化

新增历史表与编辑计数字段后，请执行：

```bash
dotnet run --project Radish.DbMigrate/Radish.DbMigrate.csproj -- init
```

---

## 后端接口

### 1) 获取帖子编辑历史

- `GET /api/v1/Post/GetEditHistory?postId={id}&pageIndex=1&pageSize=10`
- 返回：`VoPagedResult<PostEditHistoryVo>`

### 2) 获取评论编辑历史

- `GET /api/v1/Comment/GetEditHistory?commentId={id}&pageIndex=1&pageSize=10`
- 返回：`VoPagedResult<CommentEditHistoryVo>`

### 3) 编辑接口行为变化

- `PUT /api/v1/Post/Update`：支持管理员编辑他人帖子；新增次数上限校验与历史记录；请求体可携带 `ClientSubmissionId` 表示同一次编辑提交意图。
- `PUT /api/v1/Comment/Update`：支持管理员编辑他人评论；时间窗和次数按配置校验并记录历史；请求体可携带 `ClientSubmissionId` 表示同一次编辑提交意图。
- `ClientSubmissionId` 不替代权限、时间窗或编辑次数校验；它只用于网络失败、超时或用户重试时识别同一次编辑请求。

---

## 前端接入

客户端：`Frontend/radish.client`

- F4-M 后帖子与评论的正式入口统一显示为“版本”，主时间线读取完整 Revision。
- 正式版本弹层的选中快照与比较基准必须独立裁决；比较基准不可用时保留已选版本与时间线，只替换修改前表面并允许重试。
- 旧 `PostEditHistory / CommentEditHistory` 只在版本弹窗的“早期编辑记录”折叠区按需分页读取。
- 旧历史正文仅允许目标作者与 Admin / System 查看；匿名与其他读者只获得是否编辑、次数和最近编辑时间摘要。
- 旧记录继续展示帖子编辑前后标题 / 正文或评论编辑前后正文，但不提供恢复动作。

---

## 测试建议

### API 场景

1. 普通用户在 `MaxEditCount` 内可编辑，超过后被拒绝。
2. 管理员在超限后仍可编辑（开启覆盖时）。
3. 评论超过 `EditWindowMinutes`：普通用户失败，管理员可通过（开启覆盖时）。
4. 历史写入次数超过 `HistorySaveEditCount` 后不再新增历史。
5. 历史记录超过 `MaxHistoryRecords` 后自动裁剪。
6. 帖子 / 评论编辑无变化时不写历史、不递增编辑次数。
7. 同一 `ClientSubmissionId` 成功重试不新增历史，同 key 不同请求摘要返回冲突。
8. 匿名与其他读者不能读取旧历史全文；作者与 Admin / System 可以在版本弹窗查看受权兼容记录。
9. F4-M 后的新编辑只创建完整 Revision，不再新增旧历史记录。

### 联调文件

- `Radish.Api.Tests/HttpTest/Radish.Api.Forum.Core.http`
- `Radish.Api.Tests/HttpTest/Radish.Api.Forum.Comment.http`

---

## 已知边界

- 首期不支持“回滚历史版本”。
- 目前无独立后台可视化配置页，配置依赖 `appsettings`。
- 历史内容为完整快照，内容较大时应关注存储增长。
