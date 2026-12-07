using Radish.Model;

namespace Radish.IRepository;

public interface ICommunityBadgeRepository
{
    Task<CommunityBadgeRule> GetRuleAsync(bool lockForAward = false);
    Task<bool> UpdateRuleAsync(CommunityBadgeRule rule, long expectedRevision);
    Task<bool> UserExistsAsync(long tenantId, long userId, bool requireEnabled);
    Task<CommunityBadgeGrant?> GetGrantAsync(long tenantId, long userId, string badgeKey);
    Task<IReadOnlyList<CommunityBadgeGrant>> GetGrantsAsync(long tenantId, long userId, bool publicOnly);
    Task<Post?> GetPublicSourceAsync(long tenantId, long authorId, long postId);
    Task<Post?> GetFirstPublicSourceAsync(long tenantId, long authorId, DateTime sinceUtc);
    Task<bool> TryInsertGrantAsync(CommunityBadgeGrant grant);
    Task<bool> UpdateGrantAsync(CommunityBadgeGrant grant, long expectedRevision);
    Task AddActionAsync(CommunityBadgeAction action);
    Task<IReadOnlyList<CommunityBadgeAction>> GetActionsAsync(long tenantId, long userId);
}
