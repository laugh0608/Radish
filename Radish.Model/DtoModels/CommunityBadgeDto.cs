namespace Radish.Model.DtoModels;

public sealed record SetCommunityBadgeVisibilityDto(string BadgeKey, bool IsPublic, long ExpectedRevision);

public sealed record ChangeCommunityBadgeGrantDto(
    long UserId,
    string BadgeKey,
    bool Grant,
    string Reason,
    long ExpectedRevision);

public sealed record SetCommunityBadgeRuleDto(
    bool IsEnabled,
    string Reason,
    long ExpectedRevision,
    string BadgeKey = CommunityBadgeKeys.FirstPublicTopic);
