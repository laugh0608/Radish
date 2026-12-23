using System;
using System.Linq;
using System.Threading.Tasks;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging.Abstractions;
using Microsoft.Extensions.Options;
using Moq;
using Radish.Api.Tests.Repositories;
using Radish.Api.Tests.TestCollections;
using Radish.Common.CoreTool;
using Radish.Common.HttpContextTool;
using Radish.Common.OptionTool;
using Radish.IService;
using Radish.Model;
using Radish.Model.ViewModels;
using Radish.Repository;
using Radish.Repository.Base;
using Radish.Repository.UnitOfWorks;
using Radish.Service;
using SqlSugar;
using Xunit;

namespace Radish.Api.Tests.Services;

[Collection(PostgreSqlIntegrationCollection.CollectionName)]
public sealed class UserFollowFeedVisibilityTest
{
    private const long TenantId = 9;
    private const long ReaderId = 101;
    private const long AuthorId = 201;

    [Fact]
    public async Task Feeds_ShouldFilterBeforePagingAndRankingOnSqlite()
    {
        using var db = new SqlSugarScope(new ConnectionConfig
        {
            ConfigId = "main", DbType = DbType.Sqlite, ConnectionString = "Data Source=:memory:",
            IsAutoCloseConnection = false, InitKeyType = InitKeyType.Attribute
        });
        await VerifyVisibilityAsync(db);
    }

    [Fact]
    [Trait("Database", "PostgreSQL")]
    public Task Feeds_ShouldFilterBeforePagingAndRankingOnPostgreSql() =>
        TemporaryPostgreSqlDatabase.RunAsync(async connectionString =>
        {
            using var db = PostgreSqlIntegrationSqlSugarFactory.CreateScope(new ConnectionConfig
            {
                ConfigId = "main", DbType = DbType.PostgreSQL, ConnectionString = connectionString,
                IsAutoCloseConnection = true, InitKeyType = InitKeyType.Attribute
            });
            await VerifyVisibilityAsync(db);
        });

    private static async Task VerifyVisibilityAsync(SqlSugarScope db)
    {
        using var services = new ServiceCollection()
            .AddSingleton<ICurrentUserAccessor>(new Reader()).BuildServiceProvider();
        var wasBuilt = App.IsBuild;
        App.IsBuild = true;
        var previousServices = App.RootServices;
        services.ConfigureApplication();
        try
        {
            db.CodeFirst.InitTables<Post, UserFollow, UserBlock>();
            // 保留两条与屏蔽记录并存的关注关系，验证关注动态本身也会排除双方。
            db.Insertable(new[] { AuthorId, 202L, 203L }.Select(author => new UserFollow
            {
                Id = author, TenantId = TenantId, FollowerUserId = ReaderId, FollowingUserId = author
            }).ToArray()).ExecuteCommand();

            var service = CreateService(db);
            var now = DateTime.UtcNow;
            Post PostAt(int id, long tenantId = TenantId, bool published = true, bool deleted = false) =>
                new($"问题 {id}", $"正文 {id}")
                {
                    Id = id, TenantId = tenantId, AuthorId = AuthorId, PublicId = $"pst_{id:x32}",
                    IsPublished = published, IsDeleted = deleted, ViewCount = id, IsTop = id == 1,
                    PublishTime = now.AddMinutes(id - 10), CreateTime = now.AddMinutes(id - 10)
                };

            // 公共租户帖子在普通论坛可读，登录态分发仍然只读当前租户。
            db.Insertable(new[]
            {
                PostAt(1), PostAt(2), PostAt(3), PostAt(4, tenantId: 0), PostAt(5, tenantId: 10),
                PostAt(6, published: false), PostAt(7, deleted: true)
            }).ExecuteCommand();

            Assert.Equal(1, db.Updateable<Post>().SetColumns(p => p.IsEnabled == false)
                .Where(p => p.Id == 3).ExecuteCommand());
            await AssertFollowingAndNewestAsync(service, following: [2, 1], newest: [1, 2]);
            // 旧帖 1 仅在进入最近两条可见候选时置顶。恢复 3 后，1 应落在候选之外。
            await AssertRankedAsync(service, 1, 2);

            Assert.Equal(1, db.Updateable<Post>().SetColumns(p => p.IsEnabled == true)
                .Where(p => p.Id == 3).ExecuteCommand());
            await AssertFollowingAndNewestAsync(service, following: [3, 2, 1], newest: [1, 3, 2]);
            await AssertRankedAsync(service, 3, 2);

            // 最近两帖恰好占满候选上限，分别来自我屏蔽的作者和屏蔽我的作者。
            var outbound = PostAt(8);
            outbound.AuthorId = 202;
            var inbound = PostAt(9);
            inbound.AuthorId = 203;
            db.Insertable(new[] { outbound, inbound }).ExecuteCommand();
            db.Insertable(new[]
            {
                new UserBlock { Id = 1, TenantId = TenantId, BlockerUserId = ReaderId, BlockedUserId = 202, CreateTime = now },
                new UserBlock { Id = 2, TenantId = TenantId, BlockerUserId = 203, BlockedUserId = ReaderId, CreateTime = now },
                new UserBlock { Id = 3, TenantId = 10, BlockerUserId = ReaderId, BlockedUserId = AuthorId, CreateTime = now }
            }).ExecuteCommand();

            await AssertFollowingAndNewestAsync(service, following: [3, 2, 1], newest: [1, 3, 2]);
            await AssertRankedAsync(service, 3, 2);

            Assert.Equal(2, db.Updateable<UserBlock>().SetColumns(b => b.IsDeleted == true)
                .Where(b => b.TenantId == TenantId).ExecuteCommand());
            await AssertRankedAsync(service, 9, 8);
        }
        finally
        {
            previousServices.ConfigureApplication();
            App.IsBuild = wasBuilt;
        }
    }

    private static async Task AssertFollowingAndNewestAsync(
        UserFollowService service, long[] following, long[] newest)
    {
        const int size = 2;
        for (var page = 1; page <= 2; page++)
        {
            var offset = (page - 1) * size;
            AssertPage(await service.GetMyFollowingFeedAsync(ReaderId, TenantId, page, size),
                following.Length, following.Skip(offset).Take(size).ToArray());
            AssertPage(await service.GetMyDistributionFeedAsync(ReaderId, TenantId, "newest", page, size),
                newest.Length, newest.Skip(offset).Take(size).ToArray());
        }
    }

    private static async Task AssertRankedAsync(UserFollowService service, long first, long second)
    {
        foreach (var stream in new[] { "hot", "hottest", "recommend" })
        {
            AssertPage(await service.GetMyDistributionFeedAsync(ReaderId, TenantId, stream, 1, 1), 2, [first]);
            AssertPage(await service.GetMyDistributionFeedAsync(ReaderId, TenantId, stream, 2, 1), 2, [second]);
        }
    }

    private static void AssertPage(VoPagedResult<PostVo> result, int total, long[] expected)
    {
        Assert.Equal(total, result.VoTotal);
        Assert.Equal(expected, result.VoItems.Select(post => post.VoId));
    }

    private static UserFollowService CreateService(SqlSugarScope db)
    {
        var unit = new UnitOfWorkManage(db, NullLogger<UnitOfWorkManage>.Instance);
        BaseRepository<T> Repo<T>() where T : class, new() => new(unit);
        var notifications = Mock.Of<INotificationService>();
        var posts = new PostService(
            new PostRepository(unit), Repo<UserPostLike>(), Repo<PostTag>(), Repo<Category>(), Repo<Tag>(),
            Repo<PostPoll>(), Repo<PostPollOption>(), Repo<PostPollVote>(), Repo<PostQuestion>(), Repo<PostAnswer>(),
            Mock.Of<ITagService>(), Mock.Of<ICoinRewardService>(), notifications, Mock.Of<INotificationDedupService>(),
            Mock.Of<IExperienceService>(), Repo<PostEditHistory>(), Mock.Of<IAttachmentService>(),
            Options.Create(new ForumEditHistoryOptions()), Mock.Of<ISystemSettingProvider>());

        return new UserFollowService(
            new UserFollowRepository(unit), Repo<User>(), posts, Repo<Attachment>(), notifications,
            NullLogger<UserFollowService>.Instance, Options.Create(new FeedDistributionOptions { MaxCandidateCount = 2 }),
            Mock.Of<IAttachmentUrlResolver>(), new UserInteractionPolicyService(new UserBlockRepository(unit)));
    }

    private sealed class Reader : ICurrentUserAccessor
    {
        public CurrentUser Current { get; } = new() { TenantId = TenantId, UserId = ReaderId, IsAuthenticated = true };
    }
}
