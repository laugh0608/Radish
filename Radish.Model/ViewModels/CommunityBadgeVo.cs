namespace Radish.Model.ViewModels;

public sealed record PublicCommunityBadgeVo(
    string VoBadgeKey, DateTime VoGrantedAtUtc, string? VoSourcePostPublicId,
    string? VoSourceAnswerPublicId = null, string? VoSourceWikiSlug = null);

public sealed record CommunityBadgeVo(
    string VoBadgeKey,
    DateTime VoGrantedAtUtc,
    string? VoSourcePostPublicId,
    bool VoIsPublic,
    bool VoIsRevoked,
    long VoRevision,
    string? VoSourceAnswerPublicId = null,
    string? VoSourceWikiSlug = null);

public sealed record CommunityBadgeActionVo(
    string VoBadgeKey,
    string VoActionType,
    long VoOperatorId,
    string? VoReason,
    long VoRevision,
    DateTime VoOccurredAtUtc);

public sealed record CommunityBadgeAdminVo(
    CommunityBadgeVo? VoGrant,
    IReadOnlyList<CommunityBadgeActionVo> VoActions);

public sealed record CommunityBadgeRuleVo(
    string VoBadgeKey,
    bool VoIsEnabled,
    long VoRevision,
    IReadOnlyList<CommunityBadgeActionVo> VoActions);
