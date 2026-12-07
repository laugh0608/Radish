using System.Text.Json;
using Radish.Common;
using Radish.IRepository.Base;
using Radish.IRepository;
using Radish.IService;
using Radish.Model;
using Radish.Model.DtoModels;
using Radish.Shared.CustomEnum;

namespace Radish.Service;

public sealed class ReliableTaskProcessor : IReliableTaskProcessor
{
    private static readonly JsonSerializerOptions ReliableTaskJsonOptions =
        new(JsonSerializerDefaults.Web);

    private readonly IAccountDisableService? _accountDisableService;
    private readonly ICoinRewardService _coinRewardService;
    private readonly ICoinService _coinService;
    private readonly IExperienceService _experienceService;
    private readonly INotificationService _notificationService;
    private readonly IChatAttachmentBindingService _chatAttachmentBindingService;
    private readonly IBaseRepository<Post> _postRepository;
    private readonly IBaseRepository<Comment> _commentRepository;
    private readonly IChannelMessageRepository? _channelMessageRepository;
    private readonly IContentModerationCaseRepository? _contentModerationCaseRepository;
    private readonly IContentModerationRealtimeNotifier? _contentModerationRealtimeNotifier;
    private readonly INotificationInboxRepository? _notificationInboxRepository;
    private readonly INotificationPushService? _notificationPushService;
    private readonly IUserInteractionRealtimeNotifier? _userInteractionRealtimeNotifier;
    private readonly IContentRewardAuditProjectionRepository? _contentRewardAuditProjectionRepository;
    private readonly ICommunityBadgeService? _communityBadgeService;

    public ReliableTaskProcessor(
        ICoinRewardService coinRewardService,
        ICoinService coinService,
        IExperienceService experienceService,
        INotificationService notificationService,
        IChatAttachmentBindingService chatAttachmentBindingService,
        IBaseRepository<Post> postRepository,
        IBaseRepository<Comment> commentRepository,
        IChannelMessageRepository? channelMessageRepository = null,
        IContentModerationCaseRepository? contentModerationCaseRepository = null,
        IContentModerationRealtimeNotifier? contentModerationRealtimeNotifier = null,
        INotificationInboxRepository? notificationInboxRepository = null,
        INotificationPushService? notificationPushService = null,
        IUserInteractionRealtimeNotifier? userInteractionRealtimeNotifier = null,
        IContentRewardAuditProjectionRepository? contentRewardAuditProjectionRepository = null,
        IAccountDisableService? accountDisableService = null,
        ICommunityBadgeService? communityBadgeService = null)
    {
        _accountDisableService = accountDisableService;
        _communityBadgeService = communityBadgeService;
        _coinRewardService = coinRewardService;
        _coinService = coinService;
        _experienceService = experienceService;
        _notificationService = notificationService;
        _chatAttachmentBindingService = chatAttachmentBindingService;
        _postRepository = postRepository;
        _commentRepository = commentRepository;
        _channelMessageRepository = channelMessageRepository;
        _contentModerationCaseRepository = contentModerationCaseRepository;
        _contentModerationRealtimeNotifier = contentModerationRealtimeNotifier;
        _notificationInboxRepository = notificationInboxRepository;
        _notificationPushService = notificationPushService;
        _userInteractionRealtimeNotifier = userInteractionRealtimeNotifier;
        _contentRewardAuditProjectionRepository = contentRewardAuditProjectionRepository;
    }

    public async Task ProcessAsync(ReliableOutboxSnapshot message, CancellationToken cancellationToken = default)
    {
        cancellationToken.ThrowIfCancellationRequested();
        if (message.SchemaVersion != 1)
        {
            throw new PermanentReliableTaskException(
                $"不支持的可靠任务载荷版本：TaskType={message.TaskType}, Version={message.SchemaVersion}");
        }

        switch (message.TaskType)
        {
            case ReliableTaskTypes.AccountDisabled:
                if (message.SourceDatabase != ReliableOutboxSources.Main || message.TenantId < 0 ||
                    message.AggregateType != nameof(User) || !long.TryParse(message.AggregateId, out var userId) || userId <= 0 ||
                    message.IdempotencyKey != FormattableString.Invariant($"account-disable:{userId}"))
                    throw new PermanentReliableTaskException("账号停用任务主体无效");
                await (_accountDisableService ?? throw new InvalidOperationException("缺少账号停用服务"))
                    .RevokeWebSessionsAsync(message.TenantId, userId, cancellationToken);
                break;
            case ReliableTaskTypes.PostPublished:
                await ProcessPostPublishedAsync(Deserialize<PostPublishedTaskPayload>(message));
                break;
            case ReliableTaskTypes.CommunityBadgePostPublished:
                var topic = Deserialize<PostPublishedTaskPayload>(message);
                if (message.SourceDatabase != ReliableOutboxSources.Main || message.TenantId != 0 ||
                    message.AggregateType != nameof(Post) || topic.PostId <= 0 || topic.AuthorId <= 0 ||
                    message.AggregateId != topic.PostId.ToString(System.Globalization.CultureInfo.InvariantCulture) ||
                    message.IdempotencyKey != FormattableString.Invariant($"task:community-badge-post:{topic.PostId}"))
                    throw new PermanentReliableTaskException("社区徽章发布任务来源无效");
                await (_communityBadgeService ?? throw new InvalidOperationException("缺少社区徽章服务"))
                    .AwardForPublishedPostAsync(message.TenantId, topic.AuthorId, topic.PostId, message.OccurredAtUtc);
                break;
            case ReliableTaskTypes.CommunityBadgeAnswerAccepted:
                var acceptance = Deserialize<CommunityBadgeAnswerAcceptedTaskPayload>(message);
                if (message.SourceDatabase != ReliableOutboxSources.Main || message.TenantId != 0 ||
                    message.AggregateType != nameof(PostAnswerAcceptanceEvent) ||
                    acceptance.AcceptanceEventId <= 0 || acceptance.AuthorId <= 0 ||
                    message.AggregateId != acceptance.AcceptanceEventId.ToString(System.Globalization.CultureInfo.InvariantCulture) ||
                    message.IdempotencyKey != FormattableString.Invariant($"task:community-badge-accepted-answer:{acceptance.AcceptanceEventId}"))
                    throw new PermanentReliableTaskException("社区徽章采纳任务来源无效");
                await (_communityBadgeService ?? throw new InvalidOperationException("缺少社区徽章服务"))
                    .AwardForAcceptedAnswerAsync(message.TenantId, acceptance.AuthorId, acceptance.AcceptanceEventId, message.OccurredAtUtc);
                break;
            case ReliableTaskTypes.CommunityBadgeWikiContributionPublic:
                var contribution = Deserialize<CommunityBadgeWikiContributionTaskPayload>(message);
                if (message.SourceDatabase != ReliableOutboxSources.Main || message.TenantId != 0 ||
                    message.AggregateType != nameof(WikiDocument) || contribution.DocumentId <= 0 ||
                    contribution.OwnerId <= 0 || contribution.DocumentVersion <= 0 || contribution.GovernanceVersion < 0 ||
                    message.AggregateId != contribution.DocumentId.ToString(System.Globalization.CultureInfo.InvariantCulture) ||
                    message.IdempotencyKey != contribution.GetTaskKey())
                    throw new PermanentReliableTaskException("社区徽章 Wiki 贡献任务来源无效");
                await (_communityBadgeService ?? throw new InvalidOperationException("缺少社区徽章服务"))
                    .AwardForWikiContributionAsync(message.TenantId, contribution, message.OccurredAtUtc);
                break;
            case ReliableTaskTypes.PostLiked:
                await ProcessLikeAsync(
                    Deserialize<LikeEffectsTaskPayload>(message),
                    isPost: true,
                    message.TenantId,
                    message.OccurredAtUtc);
                break;
            case ReliableTaskTypes.CommentPublished:
                await ProcessCommentPublishedAsync(
                    Deserialize<CommentPublishedTaskPayload>(message),
                    message.TenantId,
                    message.OccurredAtUtc);
                break;
            case ReliableTaskTypes.CommentLiked:
                await ProcessLikeAsync(
                    Deserialize<LikeEffectsTaskPayload>(message),
                    isPost: false,
                    message.TenantId,
                    message.OccurredAtUtc);
                break;
            case ReliableTaskTypes.ExperienceLevelChanged:
                await ProcessLevelChangedAsync(
                    Deserialize<ExperienceLevelChangedTaskPayload>(message),
                    message.TenantId,
                    message.OccurredAtUtc);
                break;
            case ReliableTaskTypes.HighlightBaseReward:
                await ProcessHighlightBaseRewardAsync(Deserialize<HighlightBaseRewardTaskPayload>(message));
                break;
            case ReliableTaskTypes.HighlightBonusReward:
                await ProcessHighlightBonusRewardAsync(Deserialize<HighlightBonusRewardTaskPayload>(message));
                break;
            case ReliableTaskTypes.NotificationRequested:
                try
                {
                    var requestedNotification =
                        Deserialize<NotificationRequestedTaskPayload>(message).Notification
                        ?? throw new PermanentReliableTaskException("通知可靠任务缺少通知载荷");
                    requestedNotification.TenantId = message.TenantId;
                    requestedNotification.OccurredAtUtc = message.OccurredAtUtc;
                    await _notificationService.CreateNotificationAsync(requestedNotification);
                }
                catch (Exception exception) when (exception is ArgumentException or JsonException)
                {
                    throw new PermanentReliableTaskException(
                        $"通知可靠任务契约无效：{exception.Message}");
                }
                break;
            case ReliableTaskTypes.ChatAttachmentBinding:
                await _chatAttachmentBindingService.BindAsync(
                    Deserialize<ChatAttachmentBindingTaskPayload>(message));
                break;
            case ReliableTaskTypes.ContentModerationChatRecall:
                await ProcessContentModerationChatRecallAsync(
                    Deserialize<ContentModerationChatRecallTaskPayload>(message));
                break;
            case ReliableTaskTypes.ContentModerationChatRestore:
                await ProcessContentModerationChatRestoreAsync(
                    Deserialize<ContentModerationChatRestoreTaskPayload>(message));
                break;
            case ReliableTaskTypes.UserBlockRelationshipChanged:
                await ProcessUserBlockRelationshipChangedAsync(
                    Deserialize<UserBlockRelationshipChangedTaskPayload>(message));
                break;
            case ReliableTaskTypes.ContentRewardAuditProjection:
                await ProcessContentRewardAuditProjectionAsync(
                    Deserialize<ContentRewardAuditProjectionTaskPayload>(message),
                    message.TenantId,
                    message.OccurredAtUtc);
                break;
            default:
                throw new PermanentReliableTaskException($"未知可靠任务类型：{message.TaskType}");
        }
    }

    private async Task ProcessContentRewardAuditProjectionAsync(
        ContentRewardAuditProjectionTaskPayload payload,
        long outboxTenantId,
        DateTime outboxOccurredAtUtc)
    {
        if (_contentRewardAuditProjectionRepository == null)
        {
            throw new PermanentReliableTaskException("内容赞赏审计投影 Repository 未注册");
        }
        if (payload.TenantId != outboxTenantId || payload.OccurredAtUtc != outboxOccurredAtUtc)
        {
            throw new PermanentReliableTaskException("内容赞赏审计投影与 Outbox 权威上下文不一致");
        }
        if (payload.ContentRewardId <= 0 ||
            payload.IdempotencyRecordId <= 0 ||
            payload.CoinTransactionId <= 0)
        {
            throw new PermanentReliableTaskException("内容赞赏审计投影缺少权威业务标识");
        }

        try
        {
            await _contentRewardAuditProjectionRepository.ProjectAsync(
                new ContentRewardAuditProjectionCommand(
                    outboxTenantId,
                    payload.ContentRewardId,
                    payload.CoinTransactionId,
                    outboxOccurredAtUtc,
                    payload.OperatorName,
                    payload.OperatorId,
                    new ContentRewardAuditEntry(
                        payload.SenderEntry.UserId,
                        payload.SenderEntry.ChangeAmount,
                        payload.SenderEntry.BalanceBefore,
                        payload.SenderEntry.BalanceAfter,
                        payload.SenderEntry.ChangeType,
                        payload.SenderEntry.SourceEventKey),
                    new ContentRewardAuditEntry(
                        payload.RecipientEntry.UserId,
                        payload.RecipientEntry.ChangeAmount,
                        payload.RecipientEntry.BalanceBefore,
                        payload.RecipientEntry.BalanceAfter,
                        payload.RecipientEntry.ChangeType,
                        payload.RecipientEntry.SourceEventKey)));
        }
        catch (ContentRewardAuditProjectionConflictException)
        {
            throw new PermanentReliableTaskException("内容赞赏审计投影键对应载荷不一致");
        }
        catch (ArgumentException exception)
        {
            throw new PermanentReliableTaskException(
                $"内容赞赏审计投影载荷无效：{exception.Message}");
        }
    }

    private async Task ProcessUserBlockRelationshipChangedAsync(
        UserBlockRelationshipChangedTaskPayload payload)
    {
        if (_notificationInboxRepository == null || _notificationPushService == null)
        {
            throw new PermanentReliableTaskException("用户屏蔽关系收口依赖未注册");
        }

        if (payload.EventType == UserBlockRelationshipEventTypes.Blocked)
        {
            foreach (var (recipientUserId, actorUserId) in new[]
                     {
                         (payload.BlockerUserId, payload.BlockedUserId),
                         (payload.BlockedUserId, payload.BlockerUserId)
                     })
            {
                var result = await _notificationInboxRepository.SuppressBlockedActorsAsync(
                    payload.TenantId,
                    recipientUserId,
                    [actorUserId],
                    payload.OccurredAtUtc);
                foreach (var change in result.RecipientChanges)
                {
                    await _notificationPushService.PushInboxChangedAsync(
                        change.UserId,
                        new Radish.Model.ViewModels.NotificationInboxChangedVo
                        {
                            VoRevision = change.Summary.Revision,
                            VoUnreadGroupCount = change.Summary.UnreadGroupCount,
                            VoUnreadOccurrenceCount = change.Summary.UnreadOccurrenceCount,
                            VoReason = "UserBlockSuppressed",
                            VoRealtimePreviewAllowed = false
                        });
                }
            }
        }
        else if (payload.EventType != UserBlockRelationshipEventTypes.Unblocked)
        {
            throw new PermanentReliableTaskException($"未知用户屏蔽关系事件：{payload.EventType}");
        }

        if (_userInteractionRealtimeNotifier != null)
        {
            await _userInteractionRealtimeNotifier.NotifyRelationshipChangedAsync(
                payload.BlockerUserId,
                payload.BlockedUserId,
                payload.RelationshipVersion);
        }
    }

    private async Task ProcessContentModerationChatRecallAsync(ContentModerationChatRecallTaskPayload payload)
    {
        if (_channelMessageRepository == null || _contentModerationCaseRepository == null)
        {
            throw new PermanentReliableTaskException("内容治理 Chat 动作处理依赖未注册");
        }

        var resultCode = "TargetUnavailable";
        var message = await _channelMessageRepository.QueryFirstIncludingDeletedAsync(item =>
            item.Id == payload.MessageId && item.TenantId == payload.TenantId);
        if (message != null)
        {
            if (message.IsDeleted)
            {
                resultCode = "AlreadyRestricted";
            }
            else
            {
                var result = await _channelMessageRepository.RecallWithEffectsAsync(
                    payload.MessageId,
                    payload.OperatorUserId,
                    payload.OperatorName,
                    DateTime.UtcNow,
                    payload.TargetActionId);
                resultCode = result.AffectedRows > 0 ? "Restricted" : "AlreadyRestricted";
                if (result.AffectedRows > 0 && _contentModerationRealtimeNotifier != null)
                {
                    await _contentModerationRealtimeNotifier.NotifyChatMessageRecalledAsync(
                        payload.TenantId,
                        result.ChannelId,
                        payload.MessageId);
                }
            }
        }

        await _contentModerationCaseRepository.CompleteChatTargetActionAsync(
            new ContentModerationChatActionCompletionCommand(
                payload.TenantId,
                payload.CaseId,
                payload.TargetActionId,
                payload.OperationKey,
                true,
                resultCode,
                payload.OperatorUserId,
                payload.OperatorName,
                DateTime.UtcNow));
    }

    private async Task ProcessContentModerationChatRestoreAsync(ContentModerationChatRestoreTaskPayload payload)
    {
        if (_channelMessageRepository == null || _contentModerationCaseRepository == null)
        {
            throw new PermanentReliableTaskException("内容治理 Chat 纠正处理依赖未注册");
        }

        var result = await _channelMessageRepository.RestoreModeratedWithEffectsAsync(
            payload.MessageId,
            payload.SourceTargetActionId,
            payload.OperatorUserId,
            payload.OperatorName,
            DateTime.UtcNow);
        var resultCode = result.AffectedRows == 1 ? "Restored" : "TargetChanged";
        if (result.AffectedRows == 1 && _contentModerationRealtimeNotifier != null)
        {
            await _contentModerationRealtimeNotifier.NotifyChatMessageRestoredAsync(
                payload.TenantId,
                result.ChannelId,
                payload.MessageId);
        }

        await _contentModerationCaseRepository.CompleteChatReliefAsync(
            new ContentModerationChatReliefCompletionCommand(
                payload.TenantId,
                payload.AppealId,
                payload.TargetActionId,
                payload.OperationKey,
                true,
                resultCode,
                payload.OperatorUserId,
                payload.OperatorName,
                DateTime.UtcNow));
    }

    private async Task ProcessPostPublishedAsync(PostPublishedTaskPayload payload)
    {
        await _experienceService.GrantExperienceOnceAsync(
            payload.AuthorId,
            20,
            "POST_CREATE",
            $"exp:post-create:author:{payload.AuthorId}:post:{payload.PostId}",
            "Post",
            payload.PostId,
            "发布帖子");

        var posts = await _postRepository.QueryAsync(post => post.AuthorId == payload.AuthorId && !post.IsDeleted);
        var firstPostId = posts.OrderBy(post => post.CreateTime).ThenBy(post => post.Id).FirstOrDefault()?.Id;
        if (firstPostId == payload.PostId)
        {
            await _experienceService.GrantExperienceOnceAsync(
                payload.AuthorId,
                30,
                "FIRST_POST",
                $"exp:first-post:user:{payload.AuthorId}",
                "Post",
                payload.PostId,
                "首次发帖奖励");
        }
    }

    private async Task ProcessLikeAsync(
        LikeEffectsTaskPayload payload,
        bool isPost,
        long tenantId,
        DateTime occurredAtUtc)
    {
        if (!DateTime.TryParseExact(
                payload.RewardDateKey,
                "yyyyMMdd",
                System.Globalization.CultureInfo.InvariantCulture,
                System.Globalization.DateTimeStyles.None,
                out var rewardDate))
        {
            throw new PermanentReliableTaskException($"奖励日期格式无效：{payload.RewardDateKey}");
        }

        if (isPost)
        {
            await _coinRewardService.GrantLikeRewardAsync(payload.TargetId, payload.AuthorId, payload.LikerId, rewardDate);
        }
        else
        {
            await _coinRewardService.GrantCommentLikeRewardAsync(payload.TargetId, payload.AuthorId, payload.LikerId, rewardDate);
        }

        var businessType = isPost ? "Post" : "Comment";
        var targetKey = isPost ? "post" : "comment";
        await _experienceService.GrantExperienceOnceAsync(
            payload.AuthorId,
            2,
            "RECEIVE_LIKE",
            $"exp:receive-like:{targetKey}:user:{payload.AuthorId}:target:{payload.TargetId}:day:{payload.RewardDateKey}",
            businessType,
            payload.TargetId,
            isPost ? "帖子被点赞" : "评论被点赞");
        await _experienceService.GrantExperienceOnceAsync(
            payload.LikerId,
            1,
            "GIVE_LIKE",
            $"exp:give-like:{targetKey}:user:{payload.LikerId}:target:{payload.TargetId}:day:{payload.RewardDateKey}",
            businessType,
            payload.TargetId,
            isPost ? "点赞帖子" : "点赞评论");

        if (payload.AuthorId == payload.LikerId)
        {
            return;
        }

        var postPublicId = payload.PostPublicId;
        if (!isPost && string.IsNullOrWhiteSpace(postPublicId) && payload.PostId.HasValue)
        {
            postPublicId = (await _postRepository.QueryByIdAsync(payload.PostId.Value))?.PublicId;
        }
        var likerName = string.IsNullOrWhiteSpace(payload.LikerName)
            ? $"User-{payload.LikerId}"
            : payload.LikerName.Trim();

        await _notificationService.CreateNotificationAsync(new CreateNotificationDto
        {
            NotificationId = payload.NotificationId,
            BusinessKey = payload.NotificationWindowKey,
            Type = isPost ? NotificationType.PostLiked : NotificationType.CommentLiked,
            Title = isPost ? "帖子被点赞" : "评论被点赞",
            Content = isPost ? $"你的帖子《{payload.TargetTitleOrContent}》收到了一个赞" : payload.TargetTitleOrContent,
            Priority = (int)NotificationPriority.Low,
            BusinessType = businessType,
            BusinessId = payload.TargetId,
            TriggerId = payload.LikerId,
            TriggerName = likerName,
            ReceiverUserIds = [payload.AuthorId],
            TenantId = tenantId,
            OccurredAtUtc = occurredAtUtc,
            TemplateArguments = new Dictionary<string, string?>(StringComparer.Ordinal)
            {
                ["actorName"] = likerName,
                ["targetTitle"] = payload.TargetTitleOrContent
            },
            TargetKind = NotificationTargetKind.ForumPost,
            Target = new NotificationTargetData
            {
                PostId = payload.PostId ?? payload.TargetId,
                PostPublicId = postPublicId,
                CommentId = isPost ? null : payload.TargetId
            }
        });
    }

    private async Task ProcessCommentPublishedAsync(
        CommentPublishedTaskPayload payload,
        long tenantId,
        DateTime occurredAtUtc)
    {
        if (!DateTime.TryParseExact(
                payload.RewardDateKey,
                "yyyyMMdd",
                System.Globalization.CultureInfo.InvariantCulture,
                System.Globalization.DateTimeStyles.None,
                out var rewardDate))
        {
            throw new PermanentReliableTaskException($"奖励日期格式无效：{payload.RewardDateKey}");
        }

        await _coinRewardService.GrantCommentRewardAsync(payload.CommentId, payload.AuthorId, payload.PostId);
        await _experienceService.GrantExperienceOnceAsync(
            payload.AuthorId,
            5,
            "COMMENT_CREATE",
            $"exp:comment-create:author:{payload.AuthorId}:comment:{payload.CommentId}",
            "Comment",
            payload.CommentId,
            "发布评论");

        var comments = await _commentRepository.QueryAsync(comment => comment.AuthorId == payload.AuthorId && !comment.IsDeleted);
        var firstCommentId = comments.OrderBy(comment => comment.CreateTime).ThenBy(comment => comment.Id).FirstOrDefault()?.Id;
        if (firstCommentId == payload.CommentId)
        {
            await _experienceService.GrantExperienceOnceAsync(
                payload.AuthorId,
                10,
                "FIRST_COMMENT",
                $"exp:first-comment:user:{payload.AuthorId}",
                "Comment",
                payload.CommentId,
                "首次评论奖励");
        }

        var post = await _postRepository.QueryByIdAsync(payload.PostId);
        if (payload.ReplyTargetCommentId.HasValue && payload.ReplyTargetAuthorId.HasValue)
        {
            await _coinRewardService.GrantCommentReplyRewardAsync(
                payload.ReplyTargetCommentId.Value,
                payload.ReplyTargetAuthorId.Value,
                payload.CommentId,
                rewardDate);
            if (payload.ReplyTargetAuthorId.Value != payload.AuthorId)
            {
                await _notificationService.CreateNotificationAsync(BuildCommentNotification(
                    payload.ReplyNotificationId,
                    $"notification:comment-reply:{payload.CommentId}:receiver:{payload.ReplyTargetAuthorId.Value}",
                    "评论回复",
                    BusinessType.Comment,
                    payload.CommentId,
                    payload.ReplyTargetAuthorId.Value,
                    payload,
                    post?.PublicId,
                    post?.Title,
                    tenantId,
                    occurredAtUtc,
                    isReply: true));
            }
        }
        else if (post != null && post.AuthorId != payload.AuthorId)
        {
            await _notificationService.CreateNotificationAsync(BuildCommentNotification(
                payload.PostNotificationId,
                $"notification:post-comment:{payload.CommentId}:receiver:{post.AuthorId}",
                "帖子被评论",
                BusinessType.Post,
                payload.PostId,
                post.AuthorId,
                payload,
                post.PublicId,
                post.Title,
                tenantId,
                occurredAtUtc,
                isReply: false));
        }
    }

    private async Task ProcessLevelChangedAsync(
        ExperienceLevelChangedTaskPayload payload,
        long tenantId,
        DateTime occurredAtUtc)
    {
        if (payload.CoinReward > 0)
        {
            await _coinService.GrantCoinOnceAsync(
                payload.UserId,
                payload.CoinReward,
                "LEVEL_UP_REWARD",
                $"coin:level-up:exp-transaction:{payload.ExpTransactionId}",
                "User",
                payload.UserId,
                $"升级到 Lv.{payload.NewLevel}");
        }

        await _notificationService.CreateNotificationAsync(new CreateNotificationDto
        {
            NotificationId = payload.NotificationId,
            BusinessKey = $"notification:level-up:exp-transaction:{payload.ExpTransactionId}",
            Type = NotificationType.LevelUp,
            Title = "等级提升",
            Content = $"恭喜你从 Lv.{payload.OldLevel} 升级到 Lv.{payload.NewLevel}！获得 {payload.CoinReward} 个萝卜币奖励！",
            Priority = (int)NotificationPriority.High,
            BusinessType = BusinessType.User,
            BusinessId = payload.UserId,
            TriggerName = "系统",
            ReceiverUserIds = [payload.UserId],
            TenantId = tenantId,
            OccurredAtUtc = occurredAtUtc,
            TemplateArguments = new Dictionary<string, string?>(StringComparer.Ordinal)
            {
                ["oldLevel"] = payload.OldLevel.ToString(),
                ["newLevel"] = payload.NewLevel.ToString(),
                ["coinReward"] = payload.CoinReward.ToString()
            },
            TargetKind = NotificationTargetKind.Experience,
            Target = new NotificationTargetData { UserId = payload.UserId }
        });
    }

    private async Task ProcessHighlightBaseRewardAsync(HighlightBaseRewardTaskPayload payload)
    {
        if (payload.HighlightType == 1)
        {
            await _coinRewardService.GrantGodCommentRewardAsync(payload.CommentId, payload.AuthorId, payload.LikeCount);
        }
        else
        {
            await _coinRewardService.GrantSofaRewardAsync(payload.CommentId, payload.AuthorId, payload.LikeCount);
        }

        await _experienceService.GrantExperienceOnceAsync(
            payload.AuthorId,
            payload.HighlightType == 1 ? 50 : 30,
            payload.HighlightType == 1 ? "GOD_COMMENT" : "SOFA_COMMENT",
            payload.HighlightType == 1
                ? $"exp:highlight-base:god-comment:author:{payload.AuthorId}:comment:{payload.CommentId}"
                : $"exp:highlight-base:sofa:author:{payload.AuthorId}:comment:{payload.CommentId}",
            "Comment",
            payload.CommentId,
            payload.HighlightType == 1 ? "评论成为神评" : "评论成为沙发");
    }

    private async Task ProcessHighlightBonusRewardAsync(HighlightBonusRewardTaskPayload payload)
    {
        await _coinRewardService.GrantLikeBonusRewardAsync(
            payload.HighlightId,
            payload.AuthorId,
            payload.LikeIncrement,
            payload.HighlightType == 1 ? "GodComment" : "Sofa",
            payload.LikeCountAfter);
    }

    private static CreateNotificationDto BuildCommentNotification(
        long notificationId,
        string businessKey,
        string title,
        string businessType,
        long businessId,
        long receiverId,
        CommentPublishedTaskPayload payload,
        string? postPublicId,
        string? postTitle,
        long tenantId,
        DateTime occurredAtUtc,
        bool isReply)
    {
        return new CreateNotificationDto
        {
            NotificationId = notificationId,
            BusinessKey = businessKey,
            Type = isReply ? NotificationType.CommentReplied : NotificationType.PostCommented,
            Title = title,
            Content = payload.Content,
            Priority = (int)NotificationPriority.Normal,
            BusinessType = businessType,
            BusinessId = businessId,
            TriggerId = payload.AuthorId,
            TriggerName = payload.AuthorName,
            ReceiverUserIds = [receiverId],
            TenantId = tenantId,
            OccurredAtUtc = occurredAtUtc,
            TemplateArguments = new Dictionary<string, string?>(StringComparer.Ordinal)
            {
                ["actorName"] = payload.AuthorName,
                ["targetTitle"] = postTitle
            },
            TargetKind = NotificationTargetKind.ForumPost,
            Target = new NotificationTargetData
            {
                PostId = payload.PostId,
                PostPublicId = postPublicId,
                CommentId = payload.CommentId
            }
        };
    }

    private static TPayload Deserialize<TPayload>(ReliableOutboxSnapshot message)
    {
        return JsonSerializer.Deserialize<TPayload>(message.PayloadJson, ReliableTaskJsonOptions)
            ?? throw new PermanentReliableTaskException($"可靠任务载荷为空：{message.TaskType}");
    }
}
