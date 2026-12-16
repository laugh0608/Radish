using Radish.IRepository;
using Radish.Model;
using Radish.Repository.Base;
using Radish.Repository.UnitOfWorks;
using Radish.Shared.Constants;
using Radish.Shared.CustomEnum;
using SqlSugar;

namespace Radish.Repository;

public sealed class CommunityBadgeRepository(IUnitOfWorkManage unitOfWork) :
    BaseRepository<CommunityBadgeGrant>(unitOfWork), ICommunityBadgeRepository
{
    public async Task<CommunityBadgeRule> GetRuleAsync(long ruleId, bool lockForAward = false)
    {
        var db = DbProtectedClient;
        if (lockForAward && db.CurrentConnectionConfig.DbType == DbType.PostgreSQL)
            await LockForAwardAsync<CommunityBadgeRule>(db, ruleId);

        return await db.Queryable<CommunityBadgeRule>().InSingleAsync(ruleId)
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

    public async Task<CommunityBadgeAcceptedAnswer?> GetPublicAcceptedAnswerAsync(
        long tenantId, long authorId, long acceptanceEventId, bool lockForAward = false)
    {
        if (tenantId != 0)
            return null;

        var db = DbProtectedClient;
        if (lockForAward && db.CurrentConnectionConfig.DbType == DbType.PostgreSQL)
        {
            var questionId = await db.Queryable<PostAnswerAcceptanceEvent>().ClearFilter()
                .Where(item => item.Id == acceptanceEventId && item.TenantId == tenantId)
                .Select(item => item.PostQuestionId).FirstAsync();
            if (questionId <= 0)
                return null;
            // 与采纳纠正使用同一问题行排序，锁后按最新版本重新检查。
            await LockForAwardAsync<PostQuestion>(db, questionId);
        }

        var source = await db.Queryable<PostAnswerAcceptanceEvent, PostQuestion, Post, PostAnswer>(
                (acceptance, question, post, answer) => new JoinQueryInfos(
                    JoinType.Inner, question.Id == acceptance.PostQuestionId && question.PostId == acceptance.PostId,
                    JoinType.Inner, post.Id == question.PostId,
                    JoinType.Inner, answer.Id == acceptance.CurrentAnswerId && answer.PostId == post.Id))
            .ClearFilter()
            .Where((acceptance, question, post, answer) =>
                acceptance.Id == acceptanceEventId && acceptance.TenantId == tenantId &&
                (acceptance.EventType == PostAnswerAcceptanceEventTypes.Accepted ||
                 acceptance.EventType == PostAnswerAcceptanceEventTypes.Replaced) &&
                question.TenantId == tenantId && !question.IsDeleted && question.IsSolved &&
                question.AcceptanceRevision == acceptance.AcceptanceRevision && question.AcceptedAnswerId == answer.Id &&
                post.TenantId == tenantId && post.IsPublished && post.IsEnabled && !post.IsDeleted &&
                answer.TenantId == tenantId && answer.AuthorId == authorId &&
                answer.IsEnabled && answer.IsAccepted && !answer.IsDeleted)
            .Select((acceptance, question, post, answer) => new { Acceptance = acceptance, Post = post, Answer = answer })
            .FirstAsync();
        return source == null ? null : new CommunityBadgeAcceptedAnswer(source.Post, source.Answer, source.Acceptance);
    }

    public async Task<CommunityBadgeAnswerSource?> GetAnswerSourceAsync(long grantId) =>
        await DbProtectedClient.Queryable<CommunityBadgeAnswerSource>().InSingleAsync(grantId);

    public async Task AddAnswerSourceAsync(CommunityBadgeAnswerSource source)
    {
        if (await DbProtectedClient.Insertable(source).ExecuteCommandAsync() != 1)
            throw new InvalidOperationException("写入回答采纳徽章来源失败。");
    }

    public async Task<WikiDocumentReviewEvent?> GetPublicWikiApprovalAsync(
        long tenantId, CommunityBadgeWikiContributionTaskPayload contribution)
    {
        if (tenantId != 0)
            return null;

        var db = DbProtectedClient;
        if (db.CurrentConnectionConfig.DbType == DbType.PostgreSQL)
            await LockForAwardAsync<WikiDocument>(db, contribution.DocumentId);

        return await db.Queryable<WikiDocumentReviewEvent, WikiDocumentDraft, WikiDocument>(
                (review, draft, document) => new JoinQueryInfos(
                    JoinType.Inner, draft.Id == review.DraftId && draft.DocumentId == review.DocumentId,
                    JoinType.Inner, document.Id == review.DocumentId))
            .ClearFilter()
            .Where((review, draft, document) =>
                review.TenantId == tenantId && review.DocumentId == contribution.DocumentId &&
                review.DocumentVersion == contribution.DocumentVersion && review.Action == WikiDocumentReviewActions.Apply &&
                review.ActorUserId > 0 && review.ActorUserId != contribution.OwnerId &&
                draft.TenantId == tenantId && !draft.IsDeleted &&
                draft.ReviewState == (int)WikiDocumentDraftState.Applied &&
                draft.DraftVersion == review.DraftVersion && draft.SubmittedBy == contribution.OwnerId &&
                document.TenantId == tenantId && document.OwnerUserId == contribution.OwnerId &&
                document.Version >= contribution.DocumentVersion && document.GovernanceVersion >= contribution.GovernanceVersion &&
                document.Status == (int)WikiDocumentStatusEnum.Published &&
                document.Visibility == (int)WikiDocumentVisibilityEnum.Public && !document.IsDeleted)
            .Select((review, draft, document) => review)
            .FirstAsync();
    }

    public async Task<WikiDocument?> GetPublicWikiSourceAsync(long tenantId, long grantId) =>
        await DbProtectedClient.Queryable<CommunityBadgeWikiSource, WikiDocument>(
                (source, document) => new JoinQueryInfos(JoinType.Inner, document.Id == source.DocumentId))
            .ClearFilter()
            .Where((source, document) => tenantId == 0 && source.Id == grantId && document.TenantId == tenantId &&
                document.Status == (int)WikiDocumentStatusEnum.Published &&
                document.Visibility == (int)WikiDocumentVisibilityEnum.Public && !document.IsDeleted)
            .Select((source, document) => document)
            .FirstAsync();

    public async Task AddWikiSourceAsync(CommunityBadgeWikiSource source)
    {
        if (await DbProtectedClient.Insertable(source).ExecuteCommandAsync() != 1)
            throw new InvalidOperationException("写入 Wiki 贡献徽章来源失败。");
    }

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

    public async Task<IReadOnlyList<CommunityBadgeAction>> GetActionsAsync(long tenantId, long userId, string badgeKey) =>
        await DbProtectedClient.Queryable<CommunityBadgeAction>().ClearFilter()
            .Where(item => item.TenantId == tenantId && item.UserId == userId && item.BadgeKey == badgeKey)
            .OrderByDescending(item => item.Id)
            .Take(100)
            .ToListAsync();

    private ISugarQueryable<Post> PublicTopicQuery(long tenantId, long authorId) =>
        DbProtectedClient.Queryable<Post>().ClearFilter()
            .Where(post => tenantId == 0 && post.TenantId == tenantId && post.AuthorId == authorId &&
                           post.IsPublished && post.IsEnabled && !post.IsDeleted);

    private static Task<List<long>> LockForAwardAsync<TEntity>(ISqlSugarClient db, long targetId)
    {
        var table = RepositorySqlHelper.GetTableIdentifier<TEntity>(db);
        var id = RepositorySqlHelper.GetColumnIdentifier<TEntity>(db, nameof(CommunityBadgeRule.Id));
        return db.Ado.SqlQueryAsync<long>(
            $"SELECT {id} FROM {table} WHERE {id} = @id FOR SHARE",
            new SugarParameter("@id", targetId));
    }
}
