---
maintenance: living
---

# 通知系统 API 入口

> **状态**：当前事实入口
>
> **最后更新**：2026-12-22

当前 Controller 基础路径为 `/api/v1/Notification`，正式 Web 使用以下权威收件箱动作：

| 方法 | 路径 |
| --- | --- |
| `GET` | `/GetInbox?category=&onlyUnread=&cursor=&pageSize=` |
| `GET` | `/GetInboxSummary` |
| `PUT` | `/MarkInboxGroupsAsRead` |
| `PUT` | `/MarkAllAsRead`，请求体可指定 `category` |
| `DELETE` | `/DeleteInboxGroup/{groupId}` |
| `GET` | `/GetPreferences` |
| `PUT` | `/UpdatePreferences` |

这些接口要求 Client policy 登录态。Web 按字符串消费 LongId、revision 和计数。Flutter Native 的对象 ID 始终保留字符串，revision 和计数按非负整数精确读取。分页 cursor 携带 `Revision + LastOccurredAtUtc + GroupId`。换筛选时从第一页请求。游标格式无效时返回 `400 Notification.CursorInvalid`。游标版本过期或查询期间收件箱版本改变时返回 `409 Notification.CursorExpired`，客户端刷新当前筛选的第一页。

`GetInbox` 的列表应用查询筛选，随页摘要与 `GetInboxSummary` 都针对当前租户及用户的整个收件箱。成功的分组已读、全部已读和删除分组动作返回权威摘要，更新偏好返回偏好列表。角标以服务端的未读组数为准。

F4-G 后注册表新增 Knowledge 分类的 `WikiCollaboratorInvited / WikiReviewUpdated`，目标类型为 `DocsAuthorDraft`，使用 `voDocumentId / voDraftId` 字符串字段。服务端返回目标前重新校验文档、草稿、租户和 Owner / Accepted Editor 关系；失权或目标失效时返回不可用原因，不回退公开文档链接。

内容治理注册表包含 Governance 分类的 `ContentReportResolved / UserModerationChanged / ContentModerationDecisionAvailable / ContentModerationAppealUpdated`。前两类 `voTarget.voKind=None`，后两类分别使用 `GovernanceDecision / GovernanceAppeal`，只导航到当前用户自己的 `/me/appeals`；消费者不得构造 `/moderation` 或泄露举报者、申诉陈述和内部证据。举报、账号限制、申诉与纠正状态仍回源各自本人接口。

关系型通知由注册表的 `SuppressWhenInteractionBlocked` 明确标注，当前覆盖评论 / 轻回应、点赞、聊天提及、Direct 请求和关注。创建时若触发者与接收者任一方向存在有效 `UserBlock`，该接收者不会入箱；历史关系通知可被可靠任务标记 `SuppressedByUserBlock`，`GetInbox / GetInboxSummary` 和实时 revision 在任务完成前仍按 Main 当前关系裁剪。解除屏蔽不恢复或补发通知，Knowledge、Governance、Commerce、Growth、系统与账号安全通知不受该策略影响。

[Flutter 最近通知](../features/notification-center-deepening.md#flutter-forum-target)使用 `GetInbox` 和 `MarkInboxGroupsAsRead`，每次只写一个分组。旧 `GetNotificationList / GetUnreadCount / MarkAsRead / DeleteNotification` 为存量消费者保留，删除前必须单独审计。完整契约见 [通知中心深化与通知治理](/features/notification-center-deepening)，2026-01 至 2026-06 草稿见 [通知系统 API 方案（历史）](/records/notification-legacy/notification-api)。
