using Radish.IRepository;
using Radish.Model;
using Radish.Repository.Base;
using Radish.Repository.UnitOfWorks;
using SqlSugar;

namespace Radish.Repository;

public sealed class CommunityBadgeRepository(IUnitOfWorkManage unitOfWork) :
    BaseRepository<CommunityBadgeGrant>(unitOfWork), ICommunityBadgeRepository
{
    public async Task<CommunityBadgeRule> GetRuleAsync(bool lockForAward = false)
    {
        var db = DbProtectedClient;
        if (lockForAward && db.CurrentConnectionConfig.DbType == DbType.PostgreSQL)
        {
            var table = RepositorySqlHelper.GetTableIdentifier<CommunityBadgeRule>(db);
            var id = RepositorySqlHelper.GetColumnIdentifier<CommunityBadgeRule>(db, nameof(CommunityBadgeRule.Id));
            await db.Ado.SqlQueryAsync<long>(
                $"SELECT {id} FROM {table} WHERE {id} = @id FOR SHARE",
                new SugarParameter("@id", CommunityBadgeRule.FirstPublicTopicId));
        }

        return await db.Queryable<CommunityBadgeRule>().InSingleAsync(CommunityBadgeRule.FirstPublicTopicId)
            ?? throw new InvalidOperationException("社区徽章规则缺失，请检查 Main 数据库迁移。");
    }

    public async Task<bool> UpdateRuleAsync(CommunityBadgeRule rule, long expectedRevision) =>
        await DbProtectedClient.Updateable(rule)
            .UpdateColumns(item => new { item.IsEnabled, item.EnabledSinceUtc, item.Revision })
            .Where(item => item.Id == rule.Id && item.Revision == expectedRevision)
            .ExecuteCommandAsync() == 1;

    public Task<bool> UserExistsAsync(long tenantId, long userId, bool requireEnabled) =>
        DbProtectedClient.Queryable<User>().ClearFilter()
            .AnyAsync(user => user.Id == userId && user.TenantId == tenantId &&
                              !user.IsDeleted && (!requireEnabled || user.IsEnable));

    public async Task<CommunityBadgeGrant?> GetGrantAsync(long tenantId, long userId, string badgeKey) =>
        await DbProtectedClient.Queryable<CommunityBadgeGrant>().ClearFilter()
            .FirstAsync(item => item.TenantId == tenantId && item.UserId == userId && item.BadgeKey == badgeKey);

    public async Task<IReadOnlyList<CommunityBadgeGrant>> GetGrantsAsync(long tenantId, long userId, bool publicOnly) =>
        await DbProtectedClient.Queryable<CommunityBadgeGrant>().ClearFilter()
            .Where(item => item.TenantId == tenantId && item.UserId == userId && !item.IsRevoked)
            .WhereIF(publicOnly, item => item.IsPublic)
            .OrderByDescending(item => item.GrantedAtUtc)
            .OrderByDescending(item => item.Id)
            .ToListAsync();

    public async Task<Post?> GetPublicSourceAsync(long tenantId, long authorId, long postId) =>
        await PublicTopicQuery(tenantId, authorId).FirstAsync(post => post.Id == postId);

    public async Task<Post?> GetFirstPublicSourceAsync(long tenantId, long authorId, DateTime sinceUtc) =>
        await PublicTopicQuery(tenantId, authorId)
            .Where(post => post.PublishTime >= sinceUtc)
            .OrderBy(post => post.PublishTime)
            .OrderBy(post => post.Id)
            .FirstAsync();

    public async Task<bool> TryInsertGrantAsync(CommunityBadgeGrant grant)
    {
        var db = DbProtectedClient;
        var entity = db.EntityMaintenance.GetEntityInfo<CommunityBadgeGrant>();
        var table = RepositorySqlHelper.GetTableIdentifier(db, entity);
        var columns = new[]
        {
            nameof(CommunityBadgeGrant.Id),
            nameof(CommunityBadgeGrant.TenantId),
            nameof(CommunityBadgeGrant.UserId),
            nameof(CommunityBadgeGrant.BadgeKey),
            nameof(CommunityBadgeGrant.SourcePostId),
            nameof(CommunityBadgeGrant.GrantedAtUtc),
            nameof(CommunityBadgeGrant.IsPublic),
            nameof(CommunityBadgeGrant.IsRevoked),
            nameof(CommunityBadgeGrant.Revision)
        }.Select(name => RepositorySqlHelper.GetColumnIdentifier(db, entity, name)).ToArray();

        // SQLite 与 PostgreSQL 都在唯一约束处裁决首次授予，重复投递不会中止外层事务。
        var changed = await db.Ado.ExecuteCommandAsync($"""
            INSERT INTO {table} ({string.Join(", ", columns)})
            VALUES (@id, @tenantId, @userId, @badgeKey, @sourcePostId, @grantedAtUtc, @isPublic, @isRevoked, @revision)
            ON CONFLICT ({columns[1]}, {columns[2]}, {columns[3]}) DO NOTHING
            """,
            new SugarParameter("@id", grant.Id),
            new SugarParameter("@tenantId", grant.TenantId),
            new SugarParameter("@userId", grant.UserId),
            new SugarParameter("@badgeKey", grant.BadgeKey),
            new SugarParameter("@sourcePostId", grant.SourcePostId, typeof(long)),
            new SugarParameter("@grantedAtUtc", grant.GrantedAtUtc),
            new SugarParameter("@isPublic", grant.IsPublic),
            new SugarParameter("@isRevoked", grant.IsRevoked),
            new SugarParameter("@revision", grant.Revision));
        return changed == 1;
    }

    public async Task<bool> UpdateGrantAsync(CommunityBadgeGrant grant, long expectedRevision) =>
        await DbProtectedClient.Updateable(grant)
            .UpdateColumns(item => new { item.SourcePostId, item.GrantedAtUtc, item.IsPublic, item.IsRevoked, item.Revision })
            .Where(item => item.Id == grant.Id && item.TenantId == grant.TenantId &&
                           item.UserId == grant.UserId && item.Revision == expectedRevision)
            .ExecuteCommandAsync() == 1;

    public async Task AddActionAsync(CommunityBadgeAction action)
    {
        if (await DbProtectedClient.Insertable(action).ExecuteCommandAsync() != 1)
            throw new InvalidOperationException("写入社区徽章审计失败。");
    }

    public async Task<IReadOnlyList<CommunityBadgeAction>> GetActionsAsync(long tenantId, long userId) =>
        await DbProtectedClient.Queryable<CommunityBadgeAction>().ClearFilter()
            .Where(item => item.TenantId == tenantId && item.UserId == userId)
            .OrderByDescending(item => item.Id)
            .Take(100)
            .ToListAsync();

    private ISugarQueryable<Post> PublicTopicQuery(long tenantId, long authorId) =>
        DbProtectedClient.Queryable<Post>().ClearFilter()
            .Where(post => tenantId == 0 && post.TenantId == tenantId && post.AuthorId == authorId &&
                           post.IsPublished && post.IsEnabled && !post.IsDeleted);
}
