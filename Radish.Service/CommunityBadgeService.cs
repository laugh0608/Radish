using Radish.Common.AttributeTool;
using Radish.Common.Exceptions;
using Radish.IRepository;
using Radish.IService;
using Radish.Model;
using Radish.Model.DtoModels;
using Radish.Model.ViewModels;
using SqlSugar;

namespace Radish.Service;

public sealed class CommunityBadgeService(
    ICommunityBadgeRepository badges,
    IReliableOutboxService outbox) : ICommunityBadgeService
{
    [UseTran]
    public async Task AwardForPublishedPostAsync(long tenantId, long authorId, long postId, DateTime occurredAtUtc)
    {
        if (tenantId != 0 || authorId <= 0 || postId <= 0)
            return;

        const string key = CommunityBadgeKeys.FirstPublicTopic;
        var rule = await badges.GetRuleAsync(CommunityBadgeRule.FirstPublicTopicId, lockForAward: true);
        if (!await CanAwardAsync(rule, tenantId, authorId, key, occurredAtUtc))
            return;

        var source = await badges.GetPublicSourceAsync(tenantId, authorId, postId);
        if (source?.PublishTime is not { } publishedAt || publishedAt < rule.EnabledSinceUtc)
            return;

        var first = await badges.GetFirstPublicSourceAsync(tenantId, authorId, rule.EnabledSinceUtc);
        if (first == null)
            return;

        var grant = CreateGrant(tenantId, authorId, key, first.Id, DateTime.UtcNow);
        if (await badges.TryInsertGrantAsync(grant))
            await RecordGrantAsync(grant, 0, CommunityBadgeActionType.AutomaticGrant, null);
    }

    [UseTran]
    public async Task AwardForAcceptedAnswerAsync(long tenantId, long authorId, long acceptanceEventId, DateTime occurredAtUtc)
    {
        if (tenantId != 0 || authorId <= 0 || acceptanceEventId <= 0)
            return;

        const string key = CommunityBadgeKeys.FirstPublicAcceptedAnswer;
        var rule = await badges.GetRuleAsync(CommunityBadgeRule.FirstPublicAcceptedAnswerId, lockForAward: true);
        if (!await CanAwardAsync(rule, tenantId, authorId, key, occurredAtUtc))
            return;

        var source = await badges.GetPublicAcceptedAnswerAsync(tenantId, authorId, acceptanceEventId, lockForAward: true);
        if (source == null || source.Acceptance.CreateTime < rule.EnabledSinceUtc)
            return;

        var grant = CreateGrant(tenantId, authorId, key, source.Post.Id, DateTime.UtcNow);
        if (await badges.TryInsertGrantAsync(grant))
        {
            await badges.AddAnswerSourceAsync(new CommunityBadgeAnswerSource
            {
                Id = grant.Id,
                AcceptanceEventId = source.Acceptance.Id
            });
            await RecordGrantAsync(grant, 0, CommunityBadgeActionType.AutomaticGrant, null);
        }
    }

    [UseTran]
    public async Task AwardForWikiContributionAsync(
        long tenantId, CommunityBadgeWikiContributionTaskPayload contribution, DateTime occurredAtUtc)
    {
        if (tenantId != 0 || contribution.OwnerId <= 0 || contribution.DocumentId <= 0 ||
            contribution.DocumentVersion <= 0 || contribution.GovernanceVersion < 0)
            return;

        const string key = CommunityBadgeKeys.FirstPublicWikiContribution;
        var rule = await badges.GetRuleAsync(CommunityBadgeRule.FirstPublicWikiContributionId, lockForAward: true);
        if (!await CanAwardAsync(rule, tenantId, contribution.OwnerId, key, occurredAtUtc))
            return;

        var review = await badges.GetPublicWikiApprovalAsync(tenantId, contribution);
        if (review == null || review.CreateTime < rule.EnabledSinceUtc)
            return;

        var grant = CreateGrant(tenantId, contribution.OwnerId, key, null, DateTime.UtcNow);
        if (await badges.TryInsertGrantAsync(grant))
        {
            await badges.AddWikiSourceAsync(new CommunityBadgeWikiSource
            {
                Id = grant.Id,
                DocumentId = review.DocumentId,
                ReviewEventId = review.Id
            });
            await RecordGrantAsync(grant, 0, CommunityBadgeActionType.AutomaticGrant, null);
        }
    }

    public async Task<IReadOnlyList<CommunityBadgeVo>> GetMineAsync(long tenantId, long userId)
    {
        var grants = await badges.GetGrantsAsync(tenantId, userId, publicOnly: false);
        var result = new List<CommunityBadgeVo>(grants.Count);
        foreach (var grant in grants)
            result.Add(await ToGrantVoAsync(grant));
        return result;
    }

    public async Task<IReadOnlyList<PublicCommunityBadgeVo>> GetPublicAsync(long tenantId, long userId)
    {
        var grants = await badges.GetGrantsAsync(tenantId, userId, publicOnly: true);
        var result = new List<PublicCommunityBadgeVo>(grants.Count);
        foreach (var grant in grants)
        {
            var (postId, answerId, wikiSlug) = await GetPublicSourceAsync(grant);
            result.Add(new PublicCommunityBadgeVo(grant.BadgeKey, grant.GrantedAtUtc, postId, answerId, wikiSlug));
        }
        return result;
    }

    public async Task<CommunityBadgeVo> SetVisibilityAsync(long tenantId, long userId, SetCommunityBadgeVisibilityDto request)
    {
        _ = GetRuleId(request.BadgeKey);
        var grant = await badges.GetGrantAsync(tenantId, userId, request.BadgeKey);
        if (grant == null || grant.IsRevoked)
            throw new BusinessException("徽章当前不可用。", 404, "CommunityBadge.GrantUnavailable");
        if (grant.Revision != request.ExpectedRevision)
            throw Conflict();
        if (grant.IsPublic == request.IsPublic)
            return await ToGrantVoAsync(grant);

        grant.IsPublic = request.IsPublic;
        grant.Revision++;
        if (!await badges.UpdateGrantAsync(grant, request.ExpectedRevision))
            throw Conflict();
        return await ToGrantVoAsync(grant);
    }

    public async Task<CommunityBadgeAdminVo> GetAdminUserAsync(
        long tenantId, long userId, string badgeKey = CommunityBadgeKeys.FirstPublicTopic)
    {
        _ = GetRuleId(badgeKey);
        await EnsureUserExistsAsync(tenantId, userId, requireEnabled: false);
        var grant = await badges.GetGrantAsync(tenantId, userId, badgeKey);
        var history = await badges.GetActionsAsync(tenantId, userId, badgeKey);
        return new CommunityBadgeAdminVo(
            grant == null ? null : await ToGrantVoAsync(grant),
            history.Select(ToActionVo).ToArray());
    }

    [UseTran]
    public async Task<CommunityBadgeVo> ChangeGrantAsync(long tenantId, long operatorId, ChangeCommunityBadgeGrantDto request)
    {
        _ = GetRuleId(request.BadgeKey);
        var reason = ValidateReason(request.Reason);
        await EnsureUserExistsAsync(tenantId, request.UserId, requireEnabled: request.Grant);

        var grant = await badges.GetGrantAsync(tenantId, request.UserId, request.BadgeKey);
        if ((grant?.Revision ?? 0) != request.ExpectedRevision)
            throw Conflict();

        if (grant == null)
        {
            if (!request.Grant)
                throw new BusinessException("该用户尚未获得徽章。", 404, "CommunityBadge.GrantUnavailable");

            grant = CreateGrant(tenantId, request.UserId, request.BadgeKey, null, DateTime.UtcNow);
            if (!await badges.TryInsertGrantAsync(grant))
                throw Conflict();
            await RecordGrantAsync(grant, operatorId, CommunityBadgeActionType.ManualGrant, reason);
            return await ToGrantVoAsync(grant);
        }

        if (grant.IsRevoked != request.Grant)
            return await ToGrantVoAsync(grant);

        grant.IsRevoked = !request.Grant;
        grant.IsPublic = false;
        grant.Revision++;
        var nowUtc = DateTime.UtcNow;
        if (request.Grant)
            grant.GrantedAtUtc = nowUtc;
        if (!await badges.UpdateGrantAsync(grant, request.ExpectedRevision))
            throw Conflict();

        if (request.Grant)
            await RecordGrantAsync(grant, operatorId, CommunityBadgeActionType.Restore, reason);
        else
            await badges.AddActionAsync(CreateAction(
                tenantId, grant.UserId, grant.BadgeKey, operatorId, CommunityBadgeActionType.Revoke,
                reason, grant.Revision, nowUtc));

        return await ToGrantVoAsync(grant);
    }

    public async Task<CommunityBadgeRuleVo> GetRuleAsync(long tenantId, string badgeKey = CommunityBadgeKeys.FirstPublicTopic)
    {
        EnsureRuleTenant(tenantId);
        return await ToRuleVoAsync(badgeKey, await badges.GetRuleAsync(GetRuleId(badgeKey)));
    }

    [UseTran]
    public async Task<CommunityBadgeRuleVo> SetRuleAsync(long tenantId, long operatorId, SetCommunityBadgeRuleDto request)
    {
        EnsureRuleTenant(tenantId);
        var reason = ValidateReason(request.Reason);
        var rule = await badges.GetRuleAsync(GetRuleId(request.BadgeKey));
        if (rule.Revision != request.ExpectedRevision)
            throw Conflict();
        if (rule.IsEnabled == request.IsEnabled)
            return await ToRuleVoAsync(request.BadgeKey, rule);

        var nowUtc = DateTime.UtcNow;
        rule.IsEnabled = request.IsEnabled;
        if (rule.IsEnabled)
            rule.EnabledSinceUtc = nowUtc;
        rule.Revision++;
        if (!await badges.UpdateRuleAsync(rule, request.ExpectedRevision))
            throw Conflict();
        await badges.AddActionAsync(CreateAction(
            tenantId, 0, request.BadgeKey, operatorId,
            rule.IsEnabled ? CommunityBadgeActionType.EnableRule : CommunityBadgeActionType.DisableRule,
            reason, rule.Revision, nowUtc));
        return await ToRuleVoAsync(request.BadgeKey, rule);
    }

    private async Task<bool> CanAwardAsync(
        CommunityBadgeRule rule, long tenantId, long authorId, string badgeKey, DateTime occurredAtUtc) =>
        rule.IsEnabled && occurredAtUtc >= rule.EnabledSinceUtc &&
        await badges.GetGrantAsync(tenantId, authorId, badgeKey) == null &&
        await badges.UserExistsAsync(tenantId, authorId, requireEnabled: true);

    private async Task RecordGrantAsync(
        CommunityBadgeGrant grant, long operatorId, CommunityBadgeActionType action, string? reason)
    {
        await badges.AddActionAsync(CreateAction(
            grant.TenantId, grant.UserId, grant.BadgeKey, operatorId, action, reason, grant.Revision, grant.GrantedAtUtc));
        var eventKey = FormattableString.Invariant($"community-badge:{grant.Id}:{grant.Revision}");
        await outbox.AddAsync(
            ReliableOutboxSources.Main, grant.TenantId, ReliableTaskTypes.NotificationRequested,
            $"task:{eventKey}", nameof(CommunityBadgeGrant), grant.Id.ToString(System.Globalization.CultureInfo.InvariantCulture),
            new NotificationRequestedTaskPayload(new CreateNotificationDto
            {
                NotificationId = SnowFlakeSingle.Instance.NextId(),
                BusinessKey = eventKey,
                Type = NotificationType.CommunityBadgeGranted,
                Title = "获得社区徽章",
                Content = CommunityBadgeKeys.GetName(grant.BadgeKey, english: false)
                    ?? throw new InvalidOperationException("徽章通知缺少规则名称。"),
                TemplateArguments = new Dictionary<string, string?> { ["badgeKey"] = grant.BadgeKey },
                TargetKind = NotificationTargetKind.UserProfile,
                Target = new NotificationTargetData { UserId = grant.UserId },
                ReceiverUserIds = [grant.UserId]
            }),
            grant.GrantedAtUtc);
    }

    private static CommunityBadgeGrant CreateGrant(
        long tenantId, long userId, string badgeKey, long? sourcePostId, DateTime nowUtc) => new()
    {
        Id = SnowFlakeSingle.Instance.NextId(),
        TenantId = tenantId,
        UserId = userId,
        BadgeKey = badgeKey,
        SourcePostId = sourcePostId,
        GrantedAtUtc = nowUtc,
        Revision = 1
    };

    private static CommunityBadgeAction CreateAction(
        long tenantId, long userId, string badgeKey, long operatorId, CommunityBadgeActionType action,
        string? reason, long revision, DateTime nowUtc) => new()
    {
        Id = SnowFlakeSingle.Instance.NextId(),
        TenantId = tenantId,
        UserId = userId,
        BadgeKey = badgeKey,
        ActionType = action,
        OperatorId = operatorId,
        Reason = reason,
        Revision = revision,
        OccurredAtUtc = nowUtc
    };

    private async Task<CommunityBadgeVo> ToGrantVoAsync(CommunityBadgeGrant grant)
    {
        var (postId, answerId, wikiSlug) = await GetPublicSourceAsync(grant);
        return new CommunityBadgeVo(grant.BadgeKey, grant.GrantedAtUtc, postId,
            grant.IsPublic, grant.IsRevoked, grant.Revision, answerId, wikiSlug);
    }

    private async Task<(string? PostId, string? AnswerId, string? WikiSlug)> GetPublicSourceAsync(CommunityBadgeGrant grant)
    {
        if (grant.IsRevoked)
            return (null, null, null);

        if (grant.BadgeKey == CommunityBadgeKeys.FirstPublicWikiContribution)
            return (null, null, (await badges.GetPublicWikiSourceAsync(grant.TenantId, grant.Id))?.Slug);

        if (grant.SourcePostId is not { } postId)
            return (null, null, null);

        if (grant.BadgeKey == CommunityBadgeKeys.FirstPublicAcceptedAnswer)
        {
            var link = await badges.GetAnswerSourceAsync(grant.Id);
            var source = link == null ? null
                : await badges.GetPublicAcceptedAnswerAsync(grant.TenantId, grant.UserId, link.AcceptanceEventId);
            return (source?.Post.PublicId, source?.Answer.PublicId, null);
        }

        return ((await badges.GetPublicSourceAsync(grant.TenantId, grant.UserId, postId))?.PublicId, null, null);
    }

    private async Task<CommunityBadgeRuleVo> ToRuleVoAsync(string badgeKey, CommunityBadgeRule rule) => new(
        badgeKey, rule.IsEnabled, rule.Revision, (await badges.GetActionsAsync(0, 0, badgeKey)).Select(ToActionVo).ToArray());

    private static CommunityBadgeActionVo ToActionVo(CommunityBadgeAction action) => new(
        action.BadgeKey, action.ActionType.ToString(), action.OperatorId, action.Reason, action.Revision, action.OccurredAtUtc);

    private async Task EnsureUserExistsAsync(long tenantId, long userId, bool requireEnabled)
    {
        if (userId <= 0 || !await badges.UserExistsAsync(tenantId, userId, requireEnabled))
            throw new BusinessException("用户不存在或当前不可用。", 404, "CommunityBadge.UserUnavailable");
    }

    private static long GetRuleId(string? key) => key switch
    {
        CommunityBadgeKeys.FirstPublicTopic => CommunityBadgeRule.FirstPublicTopicId,
        CommunityBadgeKeys.FirstPublicAcceptedAnswer => CommunityBadgeRule.FirstPublicAcceptedAnswerId,
        CommunityBadgeKeys.FirstPublicWikiContribution => CommunityBadgeRule.FirstPublicWikiContributionId,
        _ => throw new BusinessException("徽章不存在。", 404, "CommunityBadge.NotFound")
    };

    private static void EnsureRuleTenant(long tenantId)
    {
        if (tenantId != 0)
            throw new BusinessException("当前租户无法管理社区徽章规则。", 403, "CommunityBadge.RuleForbidden");
    }

    private static string ValidateReason(string? reason)
    {
        var value = reason?.Trim();
        if (value is not { Length: > 0 and <= 500 })
            throw new BusinessException("请输入 1 至 500 字的操作原因。", 400, "CommunityBadge.ReasonRequired");
        return value;
    }

    private static BusinessException Conflict() =>
        new("徽章状态已变化，请重新读取。", 409, "CommunityBadge.ConcurrentConflict");
}
