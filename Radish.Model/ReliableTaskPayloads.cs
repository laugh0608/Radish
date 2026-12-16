using Radish.Model.DtoModels;

namespace Radish.Model;

public static class ReliableTaskTypes
{
    public const string AccountDisabled = "AccountDisabled";
    public const string PostPublished = "ForumPostPublishedRewards";
    public const string CommunityBadgePostPublished = "CommunityBadgePostPublished";
    public const string CommunityBadgeAnswerAccepted = "CommunityBadgeAnswerAccepted";
    public const string CommunityBadgeWikiContributionPublic = "CommunityBadgeWikiContributionPublic";
    public const string PostLiked = "ForumPostLikedEffects";
    public const string CommentPublished = "ForumCommentPublishedEffects";
    public const string CommentLiked = "ForumCommentLikedEffects";
    public const string ExperienceLevelChanged = "ExperienceLevelChanged";
    public const string HighlightBaseReward = "CommentHighlightRewardQualified";
    public const string HighlightBonusReward = "CommentHighlightBonusQualified";
    public const string NotificationRequested = "NotificationRequested";
    public const string ChatAttachmentBinding = "ChatAttachmentBinding";
    public const string ContentModerationChatRecall = "ContentModerationChatRecall";
    public const string ContentModerationChatRestore = "ContentModerationChatRestore";
    public const string UserBlockRelationshipChanged = "UserBlockRelationshipChanged";
    public const string ContentRewardAuditProjection = "ContentRewardAuditProjectionRequested";
}

public sealed record AccountDisableAudit(long OperatorId, string Reason);

public sealed record PostPublishedTaskPayload(long PostId, long AuthorId);
public sealed record CommunityBadgeAnswerAcceptedTaskPayload(long AcceptanceEventId, long AuthorId);
public sealed record CommunityBadgeWikiContributionTaskPayload(
    long DocumentId, long OwnerId, int DocumentVersion, int GovernanceVersion)
{
    public string GetTaskKey() =>
        FormattableString.Invariant($"task:community-badge-wiki:{DocumentId}:{DocumentVersion}:{GovernanceVersion}");
}

public sealed record LikeEffectsTaskPayload(
    long NotificationId,
    long TargetId,
    long? PostId,
    long AuthorId,
    long LikerId,
    string LikerName,
    string TargetTitleOrContent,
    string? PostPublicId,
    string RewardDateKey,
    string NotificationWindowKey);

public sealed record CommentPublishedTaskPayload(
    long CommentId,
    long PostId,
    long AuthorId,
    string AuthorName,
    string Content,
    string RewardDateKey,
    long? ParentId,
    long? ReplyTargetCommentId,
    long? ReplyTargetAuthorId,
    long ReplyNotificationId,
    long PostNotificationId);

public sealed record ExperienceLevelChangedTaskPayload(
    long ExpTransactionId,
    long UserId,
    int OldLevel,
    int NewLevel,
    long CoinReward,
    long NotificationId);

public sealed record HighlightBaseRewardTaskPayload(
    long HighlightId,
    long CommentId,
    long AuthorId,
    int HighlightType,
    int LikeCount);

public sealed record HighlightBonusRewardTaskPayload(
    long HighlightId,
    long AuthorId,
    int HighlightType,
    int LikeIncrement,
    int LikeCountAfter);

public sealed record NotificationRequestedTaskPayload(CreateNotificationDto Notification);

public sealed record ChatAttachmentBindingTaskPayload(
    long TenantId,
    long MessageId,
    long AttachmentId,
    long UploaderId,
    string UploaderName);

public sealed record ContentModerationChatRecallTaskPayload(
    long TenantId,
    long CaseId,
    long TargetActionId,
    long MessageId,
    string OperationKey,
    long OperatorUserId,
    string OperatorName);

public sealed record ContentModerationChatRestoreTaskPayload(
    long TenantId,
    long AppealId,
    long TargetActionId,
    long SourceTargetActionId,
    long MessageId,
    string OperationKey,
    long OperatorUserId,
    string OperatorName);

public static class UserBlockRelationshipEventTypes
{
    public const string Blocked = "Blocked";
    public const string Unblocked = "Unblocked";
}

public sealed record UserBlockRelationshipChangedTaskPayload(
    long TenantId,
    long UserBlockId,
    string EventType,
    long BlockerUserId,
    long BlockedUserId,
    long RelationshipVersion,
    DateTime OccurredAtUtc);

public sealed record ContentRewardAuditProjectionEntryPayload(
    long UserId,
    long ChangeAmount,
    long BalanceBefore,
    long BalanceAfter,
    string ChangeType,
    string SourceEventKey);

public sealed record ContentRewardAuditProjectionTaskPayload(
    long TenantId,
    long ContentRewardId,
    long IdempotencyRecordId,
    long CoinTransactionId,
    DateTime OccurredAtUtc,
    string OperatorName,
    long OperatorId,
    ContentRewardAuditProjectionEntryPayload SenderEntry,
    ContentRewardAuditProjectionEntryPayload RecipientEntry);
