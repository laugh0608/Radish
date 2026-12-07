using Radish.Model.Root;
using Radish.Model.Tenants;
using SqlSugar;

namespace Radish.Model;

public static class CommunityBadgeKeys
{
    public const string FirstPublicTopic = "first-public-topic";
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
