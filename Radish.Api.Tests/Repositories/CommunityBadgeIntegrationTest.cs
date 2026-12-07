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
using Radish.IService;
using Radish.Model;
using Radish.Model.DtoModels;
using Radish.Repository;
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
    public async Task CommunityBadgeLifecycle_ShouldPreservePrivacyAndIdempotencyOnSqlite()
    {
        var path = Path.Combine(Path.GetTempPath(), $"radish-badge-{Guid.NewGuid():N}.db");
        try
        {
            await VerifyAsync(DbType.Sqlite, $"Data Source={path};Pooling=False");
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
