using System;
using System.IO;
using System.Linq;
using System.Text.Json;
using System.Threading.Tasks;
using Castle.DynamicProxy;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging.Abstractions;
using Moq;
using Radish.Api.Tests.TestCollections;
using Radish.Common.Exceptions;
using Radish.DbMigrate;
using Radish.Extension.AopExtension;
using Radish.IRepository.Base;
using Radish.IService;
using Radish.Model;
using Radish.Model.DtoModels;
using Radish.Repository;
using Radish.Repository.Base;
using Radish.Repository.UnitOfWorks;
using Radish.Service;
using SqlSugar;
using Xunit;

namespace Radish.Api.Tests.Repositories;

[Collection(PostgreSqlIntegrationCollection.CollectionName)]
public sealed class CommunityBadgeIntegrationTest
{
    private const long Member = 32901;
    private const long OtherMember = 32902;
    private const long Admin = 15001;
    private const string Key = CommunityBadgeKeys.FirstPublicTopic;

    [Fact]
    public Task CommunityBadgeLifecycle_ShouldPreservePrivacyAndIdempotencyOnSqlite() => VerifySqliteAsync(VerifyAsync);

    [Fact]
    public Task AcceptedAnswerBadge_ShouldFollowTheEffectiveAcceptanceOnSqlite() => VerifySqliteAsync(VerifyAcceptanceAsync);

    private static async Task VerifySqliteAsync(Func<DbType, string, Task> verify)
    {
        var path = Path.Combine(Path.GetTempPath(), $"radish-badge-{Guid.NewGuid():N}.db");
        try
        {
            await verify(DbType.Sqlite, $"Data Source={path};Pooling=False");
        }
        finally
        {
            File.Delete(path);
        }
    }

    [Fact]
    [Trait("Database", "PostgreSQL")]
    public Task CommunityBadgeLifecycle_ShouldPreservePrivacyAndIdempotencyOnPostgreSql() =>
        TemporaryPostgreSqlDatabase.RunAsync(connection => VerifyAsync(DbType.PostgreSQL, connection));

    [Fact]
    [Trait("Database", "PostgreSQL")]
    public Task AcceptedAnswerBadge_ShouldFollowTheEffectiveAcceptanceOnPostgreSql() =>
        TemporaryPostgreSqlDatabase.RunAsync(connection => VerifyAcceptanceAsync(DbType.PostgreSQL, connection));

    private static async Task VerifyAsync(DbType type, string connection)
    {
        using var scope = CreateScope(type, connection);
        var db = scope.GetConnectionScope("main");
        using var services = new ServiceCollection().BuildServiceProvider();
        var migration = CommunityBadgeSchemaMigration.Instance;
        Assert.NotEmpty(migration.Verify(db, services));
        migration.Apply(db, services);
        Assert.Empty(migration.Verify(db, services));
        var cutoff = db.Queryable<CommunityBadgeRule>().InSingle(CommunityBadgeRule.FirstPublicTopicId).EnabledSinceUtc;
        migration.Apply(db, services);
        Assert.Empty(migration.Verify(db, services));
        Assert.Equal(cutoff, db.Queryable<CommunityBadgeRule>().InSingle(CommunityBadgeRule.FirstPublicTopicId).EnabledSinceUtc);

        db.CodeFirst.InitTables<User, Post, ReliableOutboxMessage>();
        var timestamp = DateTime.SpecifyKind(cutoff, DateTimeKind.Utc);
        await db.Insertable(new[]
        {
            new User { Id = Member, TenantId = 0, UserName = "badge-author", CreateTime = timestamp, IsEnable = true },
            new User { Id = OtherMember, TenantId = 9, UserName = "badge-other", CreateTime = timestamp, IsEnable = true }
        }).ExecuteCommandAsync();
        await db.Insertable(new[]
        {
            CreateTopic(390, 0, Member, timestamp.AddMinutes(-1)),
            CreateTopic(391, 0, Member, timestamp.AddSeconds(1), isEnabled: false),
            CreateTopic(392, 9, OtherMember, timestamp.AddSeconds(2)),
            CreateTopic(393, 0, Member, timestamp.AddSeconds(3)),
            CreateTopic(394, 0, Member, timestamp.AddSeconds(4))
        }).ExecuteCommandAsync();

        var service = CreateService(scope);
        await service.AwardForPublishedPostAsync(0, Member, 390, timestamp.AddMinutes(-1));
        await service.AwardForPublishedPostAsync(0, Member, 391, timestamp.AddSeconds(1));
        await service.AwardForPublishedPostAsync(9, OtherMember, 392, timestamp.AddSeconds(2));
        Assert.Empty(await service.GetMineAsync(0, Member));
        Assert.Empty(await service.GetMineAsync(9, OtherMember));

        var failure = new Mock<IReliableOutboxService>();
        failure.Setup(item => item.AddAsync(
                It.IsAny<string>(), It.IsAny<long>(), It.IsAny<string>(), It.IsAny<string>(),
                It.IsAny<string>(), It.IsAny<string>(), It.IsAny<NotificationRequestedTaskPayload>(),
                It.IsAny<DateTime>(), It.IsAny<int>()))
            .ThrowsAsync(new InvalidOperationException("outbox unavailable"));
        await Assert.ThrowsAsync<InvalidOperationException>(() => CreateService(scope, failure.Object)
            .AwardForPublishedPostAsync(0, Member, 394, timestamp.AddSeconds(4)));
        Assert.Empty(await service.GetMineAsync(0, Member));
        Assert.Empty(await db.Queryable<CommunityBadgeAction>().ToListAsync());

        // Simulate the second topic reaching the worker first, with both publications committed.
        await Task.WhenAll(AwardAsync(394), AwardAsync(393));
        var mine = Assert.Single(await service.GetMineAsync(0, Member));
        Assert.False(mine.VoIsPublic);
        Assert.Equal("pst_393", mine.VoSourcePostPublicId);
        Assert.Empty(await service.GetPublicAsync(0, Member));
        Assert.Empty(await service.GetPublicAsync(9, Member));
        var notification = Assert.Single(await db.Queryable<ReliableOutboxMessage>().ToListAsync());
        Assert.Equal(ReliableTaskTypes.NotificationRequested, notification.TaskType);
        var request = JsonSerializer.Deserialize<NotificationRequestedTaskPayload>(notification.PayloadJson);
        Assert.Equal(NotificationType.CommunityBadgeGranted, request!.Notification.Type);
        Assert.Equal(Member, Assert.Single(request.Notification.ReceiverUserIds));
        Assert.Equal(NotificationTargetKind.UserProfile, request.Notification.TargetKind);

        mine = await service.SetVisibilityAsync(0, Member, new(Key, true, mine.VoRevision));
        Assert.Equal("pst_393", Assert.Single(await service.GetPublicAsync(0, Member)).VoSourcePostPublicId);
        await db.Updateable<Post>().SetColumns(post => post.IsDeleted == true).Where(post => post.Id == 393).ExecuteCommandAsync();
        Assert.Null(Assert.Single(await service.GetPublicAsync(0, Member)).VoSourcePostPublicId);
        Assert.Equal(404, (await Assert.ThrowsAsync<BusinessException>(() =>
            service.ChangeGrantAsync(0, Admin, new(OtherMember, Key, true, "scope check", 0)))).StatusCode);

        var expired = await Assert.ThrowsAsync<BusinessException>(() =>
            service.ChangeGrantAsync(0, Admin, new(Member, Key, false, "stale change", mine.VoRevision - 1)));
        Assert.Equal(409, expired.StatusCode);
        var revoked = await service.ChangeGrantAsync(0, Admin, new(Member, Key, false, "moderation", mine.VoRevision));
        Assert.True(revoked.VoIsRevoked);
        await AwardAsync(394);
        Assert.Empty(await service.GetMineAsync(0, Member));
        Assert.Empty(await service.GetPublicAsync(0, Member));
        var restored = await service.ChangeGrantAsync(0, Admin, new(Member, Key, true, "review", revoked.VoRevision));
        Assert.False(restored.VoIsRevoked);
        Assert.False(restored.VoIsPublic);
        Assert.Equal(new[] { "Restore", "Revoke", "AutomaticGrant" },
            (await service.GetAdminUserAsync(0, Member)).VoActions.Select(action => action.VoActionType));
        Assert.Equal(2, await db.Queryable<ReliableOutboxMessage>().CountAsync());

        var rule = await service.GetRuleAsync(0);
        var disabled = await service.SetRuleAsync(0, Admin, new(false, "pause", rule.VoRevision));
        Assert.False(disabled.VoIsEnabled);
        Assert.True((await service.SetRuleAsync(0, Admin, new(true, "resume", disabled.VoRevision))).VoIsEnabled);

        async Task AwardAsync(long postId)
        {
            using var worker = CreateScope(type, connection);
            await CreateService(worker).AwardForPublishedPostAsync(0, Member, postId, timestamp.AddSeconds(4));
        }
    }

    private static async Task VerifyAcceptanceAsync(DbType type, string connection)
    {
        const string key = CommunityBadgeKeys.FirstPublicAcceptedAnswer;
        var answerId = PostAnswer.GeneratePublicId();
        var replacementId = PostAnswer.GeneratePublicId();
        using var scope = CreateScope(type, connection);
        using var services = new ServiceCollection().BuildServiceProvider();
        var db = scope.GetConnectionScope("main");
        CommunityBadgeSchemaMigration.Instance.Apply(db, services);
        var migration = AcceptedAnswerBadgeSchemaMigration.Instance;
        Assert.NotEmpty(migration.Verify(db, services));
        migration.Apply(db, services);
        Assert.Empty(migration.Verify(db, services));
        var cutoff = db.Queryable<CommunityBadgeRule>().InSingle(CommunityBadgeRule.FirstPublicAcceptedAnswerId).EnabledSinceUtc;
        migration.Apply(db, services);
        Assert.Equal(cutoff, db.Queryable<CommunityBadgeRule>().InSingle(CommunityBadgeRule.FirstPublicAcceptedAnswerId).EnabledSinceUtc);
        Assert.Empty(CommunityBadgeSchemaMigration.Instance.Verify(db, services));

        db.CodeFirst.InitTables<User, Post, PostQuestion, PostAnswer>();
        db.CodeFirst.InitTables<PostAnswerAcceptanceEvent, ContentSubmissionRecord, ReliableOutboxMessage>();
        var timestamp = DateTime.SpecifyKind(cutoff.AddMinutes(-1), DateTimeKind.Utc);
        await db.Insertable(new[]
        {
            new User { Id = Member, UserName = "answer-author", CreateTime = timestamp, IsEnable = true },
            new User { Id = OtherMember, UserName = "replacement-author", CreateTime = timestamp, IsEnable = true },
            new User { Id = Admin, UserName = "question-owner", CreateTime = timestamp, IsEnable = true }
        }).ExecuteCommandAsync();
        await db.Insertable(CreateTopic(400, 0, Admin, timestamp)).ExecuteCommandAsync();
        await db.Insertable(new PostQuestion { Id = 401, PostId = 400, AnswerCount = 2, CreateTime = timestamp }).ExecuteCommandAsync();
        await db.Insertable(new[]
        {
            new PostAnswer { Id = 402, PostId = 400, PublicId = answerId, AuthorId = Member, CreateTime = timestamp, Content = "Answer" },
            new PostAnswer { Id = 403, PostId = 400, PublicId = replacementId, AuthorId = OtherMember, CreateTime = timestamp, Content = "Replacement" }
        }).ExecuteCommandAsync();

        var unit = new UnitOfWorkManage(scope, NullLogger<UnitOfWorkManage>.Instance);
        var outboxRepository = new ReliableOutboxRepository(scope);
        var forum = new ForumQuestionService(new ForumQuestionRepository(unit),
            new ContentSubmissionService(new BaseRepository<ContentSubmissionRecord>(unit), unit),
            Mock.Of<IUserInteractionPolicyService>(), new ReliableOutboxService(outboxRepository));
        var questions = new ProxyGenerator().CreateInterfaceProxyWithTarget<IForumQuestionService>(forum, new TranAop(unit));
        var badges = CreateService(scope);
        var processor = CreateProcessor(badges);

        await questions.AcceptAnswerAsync(0, "pst_400", answerId, 0, Admin, "admin", "first-accept");
        var initial = await LatestTaskAsync();
        await Assert.ThrowsAsync<PermanentReliableTaskException>(() =>
            processor.ProcessAsync(initial with { SourceDatabase = ReliableOutboxSources.Chat }));
        await processor.ProcessAsync(initial with { OccurredAtUtc = timestamp });
        Assert.Empty(await badges.GetMineAsync(0, Member));
        await questions.RevokeAcceptanceAsync(0, "pst_400", 1, Admin, "admin", "first-revoke");
        await processor.ProcessAsync(initial);
        Assert.Empty(await badges.GetMineAsync(0, Member));

        await questions.AcceptAnswerAsync(0, "pst_400", answerId, 2, Admin, "admin", "second-accept");
        var effective = await LatestTaskAsync();
        await db.Updateable<Post>().SetColumns(post => post.IsEnabled == false).Where(post => post.Id == 400).ExecuteCommandAsync();
        await processor.ProcessAsync(effective);
        Assert.Empty(await badges.GetMineAsync(0, Member));
        await db.Updateable<Post>().SetColumns(post => post.IsEnabled == true).Where(post => post.Id == 400).ExecuteCommandAsync();
        await Task.WhenAll(DeliverAsync(effective), DeliverAsync(effective));

        var badge = Assert.Single(await badges.GetMineAsync(0, Member));
        Assert.Equal(key, badge.VoBadgeKey);
        Assert.Equal("pst_400", badge.VoSourcePostPublicId);
        Assert.Equal(answerId, badge.VoSourceAnswerPublicId);
        Assert.False(badge.VoIsPublic);
        Assert.Empty(await badges.GetPublicAsync(0, Member));
        Assert.Empty(await badges.GetPublicAsync(9, Member));
        badge = await badges.SetVisibilityAsync(0, Member, new(key, true, badge.VoRevision));
        Assert.Equal(answerId, Assert.Single(await badges.GetPublicAsync(0, Member)).VoSourceAnswerPublicId);
        await db.Updateable<PostAnswer>().SetColumns(answer => answer.IsEnabled == false).Where(answer => answer.Id == 402).ExecuteCommandAsync();
        Assert.Null(Assert.Single(await badges.GetPublicAsync(0, Member)).VoSourcePostPublicId);
        await db.Updateable<PostAnswer>().SetColumns(answer => answer.IsEnabled == true).Where(answer => answer.Id == 402).ExecuteCommandAsync();
        Assert.Equal(answerId, Assert.Single(await badges.GetPublicAsync(0, Member)).VoSourceAnswerPublicId);

        await questions.AcceptAnswerAsync(0, "pst_400", replacementId, 3, Admin, "admin", "replace-answer");
        await processor.ProcessAsync(effective);
        await processor.ProcessAsync(await LatestTaskAsync());
        var retained = Assert.Single(await badges.GetPublicAsync(0, Member));
        Assert.Equal(key, retained.VoBadgeKey);
        Assert.Null(retained.VoSourceAnswerPublicId);
        Assert.Null(retained.VoSourcePostPublicId);
        Assert.Equal(replacementId, Assert.Single(await badges.GetMineAsync(0, OtherMember)).VoSourceAnswerPublicId);

        var topic = await badges.ChangeGrantAsync(0, Admin, new(Member, Key, true, "manual topic", 0));
        Assert.False(topic.VoIsPublic);
        Assert.Equal(2, (await badges.GetMineAsync(0, Member)).Count);
        Assert.Equal("ManualGrant", Assert.Single((await badges.GetAdminUserAsync(0, Member)).VoActions).VoActionType);
        var manualAcceptance = await badges.ChangeGrantAsync(0, Admin, new(Admin, key, true, "manual acceptance", 0));
        Assert.Null(manualAcceptance.VoSourceAnswerPublicId);
        Assert.Null(manualAcceptance.VoSourcePostPublicId);
        var revoked = await badges.ChangeGrantAsync(0, Admin, new(Member, key, false, "admin revoke", badge.VoRevision));
        Assert.True(revoked.VoIsRevoked);
        await processor.ProcessAsync(effective);
        Assert.Empty(await badges.GetPublicAsync(0, Member));
        Assert.Equal(new[] { "Revoke", "AutomaticGrant" },
            (await badges.GetAdminUserAsync(0, Member, key)).VoActions.Select(item => item.VoActionType));
        Assert.Equal(2, await db.Queryable<CommunityBadgeAnswerSource>().CountAsync());

        var notifications = await db.Queryable<ReliableOutboxMessage>()
            .Where(task => task.TaskType == ReliableTaskTypes.NotificationRequested).ToListAsync();
        var automaticNotification = Assert.Single(notifications
                .Select(item => JsonSerializer.Deserialize<NotificationRequestedTaskPayload>(item.PayloadJson)!.Notification),
            item => item.Type == NotificationType.CommunityBadgeGranted && item.ReceiverUserIds.Single() == Member &&
                item.TemplateArguments!["badgeKey"] == key);
        Assert.Equal("首次公开回答获采纳", automaticNotification.Content);
        Assert.Equal(NotificationTargetKind.UserProfile, automaticNotification.TargetKind);

        var rule = await badges.GetRuleAsync(0, key);
        Assert.False((await badges.SetRuleAsync(0, Admin, new(false, "disable acceptance", rule.VoRevision, key))).VoIsEnabled);
        Assert.True((await badges.GetRuleAsync(0)).VoIsEnabled);

        async Task<ReliableOutboxSnapshot> LatestTaskAsync()
        {
            var task = await db.Queryable<ReliableOutboxMessage>()
                .Where(item => item.TaskType == ReliableTaskTypes.CommunityBadgeAnswerAccepted)
                .OrderByDescending(item => item.Id).FirstAsync();
            Assert.NotNull(task);
            return (await outboxRepository.QueryByIdAsync(ReliableOutboxSources.Main, task.Id))!;
        }

        async Task DeliverAsync(ReliableOutboxSnapshot task)
        {
            using var worker = CreateScope(type, connection);
            await CreateProcessor(CreateService(worker)).ProcessAsync(task);
        }
    }

    private static ReliableTaskProcessor CreateProcessor(ICommunityBadgeService badges) => new(
        Mock.Of<ICoinRewardService>(), Mock.Of<ICoinService>(), Mock.Of<IExperienceService>(), Mock.Of<INotificationService>(),
        Mock.Of<IChatAttachmentBindingService>(), Mock.Of<IBaseRepository<Post>>(), Mock.Of<IBaseRepository<Comment>>(),
        communityBadgeService: badges);

    private static SqlSugarScope CreateScope(DbType type, string connection)
    {
        var config = new ConnectionConfig
        {
            ConfigId = "main",
            DbType = type,
            ConnectionString = connection,
            InitKeyType = InitKeyType.Attribute,
            IsAutoCloseConnection = true
        };
        return type == DbType.PostgreSQL
            ? PostgreSqlIntegrationSqlSugarFactory.CreateScope(config)
            : new SqlSugarScope(config);
    }

    private static ICommunityBadgeService CreateService(SqlSugarScope scope, IReliableOutboxService? outbox = null)
    {
        var unitOfWork = new UnitOfWorkManage(scope, NullLogger<UnitOfWorkManage>.Instance);
        var service = new CommunityBadgeService(
            new CommunityBadgeRepository(unitOfWork), outbox ?? new ReliableOutboxService(new ReliableOutboxRepository(scope)));
        return new ProxyGenerator().CreateInterfaceProxyWithTarget<ICommunityBadgeService>(service, new TranAop(unitOfWork));
    }

    private static Post CreateTopic(long id, long tenantId, long authorId, DateTime publishedUtc, bool isEnabled = true) => new()
    {
        Id = id,
        PublicId = $"pst_{id}",
        AuthorId = authorId,
        TenantId = tenantId,
        Title = $"Topic {id}",
        Content = "Test topic",
        IsPublished = true,
        PublishTime = publishedUtc,
        CreateTime = publishedUtc,
        IsEnabled = isEnabled
    };
}
