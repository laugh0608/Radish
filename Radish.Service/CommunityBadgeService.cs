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

        var rule = await badges.GetRuleAsync(lockForAward: true);
        if (!rule.IsEnabled || occurredAtUtc < rule.EnabledSinceUtc ||
            await badges.GetGrantAsync(tenantId, authorId, CommunityBadgeKeys.FirstPublicTopic) != null ||
            !await badges.UserExistsAsync(tenantId, authorId, requireEnabled: true))
            return;

        var source = await badges.GetPublicSourceAsync(tenantId, authorId, postId);
        if (source?.PublishTime is not { } publishedAt || publishedAt < rule.EnabledSinceUtc)
            return;

        var first = await badges.GetFirstPublicSourceAsync(tenantId, authorId, rule.EnabledSinceUtc);
        if (first == null)
            return;

        var grant = CreateGrant(tenantId, authorId, first.Id, DateTime.UtcNow);
        if (await badges.TryInsertGrantAsync(grant))
            await RecordGrantAsync(grant, 0, CommunityBadgeActionType.AutomaticGrant, null);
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
            result.Add(new PublicCommunityBadgeVo(
                grant.BadgeKey, grant.GrantedAtUtc, await GetSourcePublicIdAsync(grant)));
        }
        return result;
    }

    public async Task<CommunityBadgeVo> SetVisibilityAsync(long tenantId, long userId, SetCommunityBadgeVisibilityDto request)
    {
        ValidateKey(request.BadgeKey);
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

    public async Task<CommunityBadgeAdminVo> GetAdminUserAsync(long tenantId, long userId)
    {
        await EnsureUserExistsAsync(tenantId, userId, requireEnabled: false);
        var grant = await badges.GetGrantAsync(tenantId, userId, CommunityBadgeKeys.FirstPublicTopic);
        var history = await badges.GetActionsAsync(tenantId, userId);
        return new CommunityBadgeAdminVo(
            grant == null ? null : await ToGrantVoAsync(grant),
            history.Select(ToActionVo).ToArray());
    }

    [UseTran]
    public async Task<CommunityBadgeVo> ChangeGrantAsync(long tenantId, long operatorId, ChangeCommunityBadgeGrantDto request)
    {
        ValidateKey(request.BadgeKey);
        var reason = ValidateReason(request.Reason);
        await EnsureUserExistsAsync(tenantId, request.UserId, requireEnabled: request.Grant);

        var grant = await badges.GetGrantAsync(tenantId, request.UserId, request.BadgeKey);
        if ((grant?.Revision ?? 0) != request.ExpectedRevision)
            throw Conflict();

        if (grant == null)
        {
            if (!request.Grant)
                throw new BusinessException("该用户尚未获得徽章。", 404, "CommunityBadge.GrantUnavailable");

            grant = CreateGrant(tenantId, request.UserId, null, DateTime.UtcNow);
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
                tenantId, grant.UserId, operatorId, CommunityBadgeActionType.Revoke, reason, grant.Revision, nowUtc));

        return await ToGrantVoAsync(grant);
    }

    public async Task<CommunityBadgeRuleVo> GetRuleAsync(long tenantId)
    {
        EnsureRuleTenant(tenantId);
        return await ToRuleVoAsync(await badges.GetRuleAsync());
    }

    [UseTran]
    public async Task<CommunityBadgeRuleVo> SetRuleAsync(long tenantId, long operatorId, SetCommunityBadgeRuleDto request)
    {
        EnsureRuleTenant(tenantId);
        var reason = ValidateReason(request.Reason);
        var rule = await badges.GetRuleAsync();
        if (rule.Revision != request.ExpectedRevision)
            throw Conflict();
        if (rule.IsEnabled == request.IsEnabled)
            return await ToRuleVoAsync(rule);

        var nowUtc = DateTime.UtcNow;
        rule.IsEnabled = request.IsEnabled;
        if (rule.IsEnabled)
            rule.EnabledSinceUtc = nowUtc;
        rule.Revision++;
        if (!await badges.UpdateRuleAsync(rule, request.ExpectedRevision))
            throw Conflict();
        await badges.AddActionAsync(CreateAction(
            tenantId, 0, operatorId,
            rule.IsEnabled ? CommunityBadgeActionType.EnableRule : CommunityBadgeActionType.DisableRule,
            reason, rule.Revision, nowUtc));
        return await ToRuleVoAsync(rule);
    }

    private async Task RecordGrantAsync(
        CommunityBadgeGrant grant, long operatorId, CommunityBadgeActionType action, string? reason)
    {
        await badges.AddActionAsync(CreateAction(
            grant.TenantId, grant.UserId, operatorId, action, reason, grant.Revision, grant.GrantedAtUtc));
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
                Content = "首次发布公开主题",
                TemplateArguments = new Dictionary<string, string?> { ["badgeKey"] = grant.BadgeKey },
                TargetKind = NotificationTargetKind.UserProfile,
                Target = new NotificationTargetData { UserId = grant.UserId },
                ReceiverUserIds = [grant.UserId]
            }),
            grant.GrantedAtUtc);
    }

    private static CommunityBadgeGrant CreateGrant(long tenantId, long userId, long? sourcePostId, DateTime nowUtc) => new()
    {
        Id = SnowFlakeSingle.Instance.NextId(),
        TenantId = tenantId,
        UserId = userId,
        BadgeKey = CommunityBadgeKeys.FirstPublicTopic,
        SourcePostId = sourcePostId,
        GrantedAtUtc = nowUtc,
        Revision = 1
    };

    private static CommunityBadgeAction CreateAction(
        long tenantId, long userId, long operatorId, CommunityBadgeActionType action,
        string? reason, long revision, DateTime nowUtc) => new()
    {
        Id = SnowFlakeSingle.Instance.NextId(),
        TenantId = tenantId,
        UserId = userId,
        BadgeKey = CommunityBadgeKeys.FirstPublicTopic,
        ActionType = action,
        OperatorId = operatorId,
        Reason = reason,
        Revision = revision,
        OccurredAtUtc = nowUtc
    };

    private async Task<CommunityBadgeVo> ToGrantVoAsync(CommunityBadgeGrant grant) => new(
        grant.BadgeKey, grant.GrantedAtUtc, await GetSourcePublicIdAsync(grant),
        grant.IsPublic, grant.IsRevoked, grant.Revision);

    private async Task<string?> GetSourcePublicIdAsync(CommunityBadgeGrant grant) =>
        !grant.IsRevoked && grant.SourcePostId is { } postId
            ? (await badges.GetPublicSourceAsync(grant.TenantId, grant.UserId, postId))?.PublicId
            : null;

    private async Task<CommunityBadgeRuleVo> ToRuleVoAsync(CommunityBadgeRule rule) => new(
        CommunityBadgeKeys.FirstPublicTopic, rule.IsEnabled, rule.Revision,
        (await badges.GetActionsAsync(0, 0)).Select(ToActionVo).ToArray());

    private static CommunityBadgeActionVo ToActionVo(CommunityBadgeAction action) => new(
        action.BadgeKey, action.ActionType.ToString(), action.OperatorId, action.Reason, action.Revision, action.OccurredAtUtc);

    private async Task EnsureUserExistsAsync(long tenantId, long userId, bool requireEnabled)
    {
        if (userId <= 0 || !await badges.UserExistsAsync(tenantId, userId, requireEnabled))
            throw new BusinessException("用户不存在或当前不可用。", 404, "CommunityBadge.UserUnavailable");
    }

    private static void ValidateKey(string? key)
    {
        if (!string.Equals(key, CommunityBadgeKeys.FirstPublicTopic, StringComparison.Ordinal))
            throw new BusinessException("徽章不存在。", 404, "CommunityBadge.NotFound");
    }

    private static void EnsureRuleTenant(long tenantId)
    {
        if (tenantId != 0)
            throw new BusinessException("当前租户无法管理公开主题徽章规则。", 403, "CommunityBadge.RuleForbidden");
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
