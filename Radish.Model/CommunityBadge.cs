using Radish.Model.Root;
using Radish.Model.Tenants;
using SqlSugar;

namespace Radish.Model;

public static class CommunityBadgeKeys
{
    public const string FirstPublicTopic = "first-public-topic";
    public const string FirstPublicAcceptedAnswer = "first-public-accepted-answer";
    public const string FirstPublicWikiContribution = "first-public-wiki-contribution";

    public static string? GetName(string? key, bool english) => key switch
    {
        FirstPublicTopic => english ? "First public topic" : "首次发布公开主题",
        FirstPublicAcceptedAnswer => english ? "First public answer accepted" : "首次公开回答获采纳",
        FirstPublicWikiContribution => english ? "First public Wiki contribution approved" : "首次公开 Wiki 贡献获批",
        _ => null
    };
}

public enum CommunityBadgeActionType
{
    AutomaticGrant = 1,
    ManualGrant,
    Revoke,
    Restore,
    EnableRule,
    DisableRule
}

[SugarTable("CommunityBadgeRule")]
public sealed class CommunityBadgeRule : RootEntityTKey<long>
{
    public const long FirstPublicTopicId = 1;
    public const long FirstPublicAcceptedAnswerId = 2;
    public const long FirstPublicWikiContributionId = 3;
    public bool IsEnabled { get; set; }
    public DateTime EnabledSinceUtc { get; set; }
    public long Revision { get; set; }
}

[SugarTable("CommunityBadgeGrant")]
[SugarIndex("idx_community_badge_grant_owner", nameof(TenantId), OrderByType.Asc,
    nameof(UserId), OrderByType.Asc, nameof(BadgeKey), OrderByType.Asc, IsUnique = true)]
public sealed class CommunityBadgeGrant : RootEntityTKey<long>, ITenantEntity
{
    public long TenantId { get; set; }
    public long UserId { get; set; }
    [SugarColumn(Length = 48)]
    public string BadgeKey { get; set; } = string.Empty;
    [SugarColumn(IsNullable = true)]
    public long? SourcePostId { get; set; }
    public DateTime GrantedAtUtc { get; set; }
    public bool IsPublic { get; set; }
    public bool IsRevoked { get; set; }
    public long Revision { get; set; }
}

[SugarTable("CommunityBadgeAnswerSource")]
public sealed class CommunityBadgeAnswerSource : RootEntityTKey<long>
{
    // Id 与授予记录 ID 一致，来源固定到发放时的采纳事实。
    public long AcceptanceEventId { get; set; }
}

public sealed record CommunityBadgeAcceptedAnswer(Post Post, PostAnswer Answer, PostAnswerAcceptanceEvent Acceptance);

[SugarTable("CommunityBadgeWikiSource")]
public sealed class CommunityBadgeWikiSource : RootEntityTKey<long>
{
    // Id 与授予记录 ID 一致。审核凭证固定，公开链接使用文档当前 Slug。
    public long DocumentId { get; set; }
    public long ReviewEventId { get; set; }
}

[SugarTable("CommunityBadgeAction")]
[SugarIndex("idx_community_badge_action_user", nameof(TenantId), OrderByType.Asc,
    nameof(UserId), OrderByType.Asc, nameof(Id), OrderByType.Desc)]
public sealed class CommunityBadgeAction : RootEntityTKey<long>, ITenantEntity
{
    public long TenantId { get; set; }
    public long UserId { get; set; }
    [SugarColumn(Length = 48)]
    public string BadgeKey { get; set; } = string.Empty;
    public CommunityBadgeActionType ActionType { get; set; }
    public long OperatorId { get; set; }
    [SugarColumn(Length = 500, IsNullable = true)]
    public string? Reason { get; set; }
    public long Revision { get; set; }
    public DateTime OccurredAtUtc { get; set; }
}
