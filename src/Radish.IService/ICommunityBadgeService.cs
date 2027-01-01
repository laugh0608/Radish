using Radish.Model;
using Radish.Model.DtoModels;
using Radish.Model.ViewModels;

namespace Radish.IService;

public interface ICommunityBadgeService
{
    Task AwardForPublishedPostAsync(long tenantId, long authorId, long postId, DateTime occurredAtUtc);
    Task AwardForAcceptedAnswerAsync(long tenantId, long authorId, long acceptanceEventId, DateTime occurredAtUtc);
    Task AwardForWikiContributionAsync(long tenantId, CommunityBadgeWikiContributionTaskPayload contribution, DateTime occurredAtUtc);
    Task<IReadOnlyList<CommunityBadgeVo>> GetMineAsync(long tenantId, long userId);
    Task<IReadOnlyList<PublicCommunityBadgeVo>> GetPublicAsync(long tenantId, long userId);
    Task<CommunityBadgeVo> SetVisibilityAsync(long tenantId, long userId, SetCommunityBadgeVisibilityDto request);
    Task<CommunityBadgeAdminVo> GetAdminUserAsync(long tenantId, long userId, string badgeKey = CommunityBadgeKeys.FirstPublicTopic);
    Task<CommunityBadgeVo> ChangeGrantAsync(long tenantId, long operatorId, ChangeCommunityBadgeGrantDto request);
    Task<CommunityBadgeRuleVo> GetRuleAsync(long tenantId, string badgeKey = CommunityBadgeKeys.FirstPublicTopic);
    Task<CommunityBadgeRuleVo> SetRuleAsync(long tenantId, long operatorId, SetCommunityBadgeRuleDto request);
}
