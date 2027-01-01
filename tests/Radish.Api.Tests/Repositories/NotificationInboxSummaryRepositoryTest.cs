using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Threading.Tasks;
using Microsoft.Extensions.Logging.Abstractions;
using Moq;
using Radish.Api.Tests.TestCollections;
using Radish.Common.Exceptions;
using Radish.Extension.SqlSugarExtension;
using Radish.IRepository;
using Radish.IService;
using Radish.Model;
using Radish.Model.DtoModels;
using Radish.Model.ViewModels;
using Radish.Repository;
using Radish.Repository.UnitOfWorks;
using Radish.Service;
using SqlSugar;
using Xunit;

namespace Radish.Api.Tests.Repositories;

[Collection(PostgreSqlIntegrationCollection.CollectionName)]
public sealed class NotificationInboxSummaryRepositoryTest
{
    private const long TenantId = 9;
    private const long UserId = 3101;
    private static readonly DateTime NowUtc = new(2026, 12, 1, 8, 0, 0, DateTimeKind.Utc);

    [Fact]
    public Task Summary_ShouldPreserveCountsAndVisibilityOnSqlite() =>
        RunSqliteAsync(VerifySummaryAsync);

    [Fact]
    public Task Inbox_ShouldPreservePageOrderAndRejectConcurrentChangesOnSqlite() =>
        RunSqliteAsync(VerifyInboxAsync);

    [Fact]
    [Trait("Database", "PostgreSQL")]
    public Task Summary_ShouldPreserveCountsAndVisibilityOnPostgreSql() =>
        TemporaryPostgreSqlDatabase.RunAsync(connectionString =>
            VerifySummaryAsync(CreateConfig(DbType.PostgreSQL, connectionString)));

    [Fact]
    [Trait("Database", "PostgreSQL")]
    public Task Inbox_ShouldPreservePageOrderAndRejectConcurrentChangesOnPostgreSql() =>
        TemporaryPostgreSqlDatabase.RunAsync(connectionString =>
            VerifyInboxAsync(CreateConfig(DbType.PostgreSQL, connectionString)));

    [Fact]
    [Trait("Database", "PostgreSQL")]
    public Task Summary_ShouldUseEachPostgreSqlConnectionIdentifierMapping() =>
        TemporaryPostgreSqlDatabase.RunAsync(async lowercaseConnectionString =>
        {
            using var lowercase = CreateScope(CreateConfig(DbType.PostgreSQL, lowercaseConnectionString));
            InitializeSchema(lowercase);
            Assert.Equal(0, (await CreateRepository(lowercase).GetSummaryAsync(TenantId, UserId)).Revision);

            await TemporaryPostgreSqlDatabase.RunAsync(async preservingCaseConnectionString =>
            {
                var config = CreateConfig(DbType.PostgreSQL, preservingCaseConnectionString);
                config.MoreSettings = new ConnMoreSettings
                {
                    PgSqlIsAutoToLower = false,
                    PgSqlIsAutoToLowerCodeFirst = false
                };
                using var preservingCase = new SqlSugarScope(config);
                var db = InitializeSchema(preservingCase);
                var selects = CaptureSelects(db);

                Assert.Equal(0, (await CreateRepository(preservingCase).GetSummaryAsync(TenantId, UserId)).Revision);
                Assert.Contains("\"NotificationInboxState\"", Assert.Single(selects), StringComparison.Ordinal);
            });
        });

    private static async Task VerifySummaryAsync(ConnectionConfig config)
    {
        using var scope = CreateScope(config);
        var db = InitializeSchema(scope);
        var repository = CreateRepository(scope);
        var empty = await repository.GetSummaryAsync(TenantId, UserId);
        Assert.Equal(0, await repository.GetRevisionAsync(TenantId, UserId));
        Assert.Equal(DateTime.UnixEpoch, empty.LastChangedAtUtc);
        Assert.Equal(0, empty.UnreadGroupCount);
        Assert.Equal(0, empty.UnreadOccurrenceCount);
        Assert.Empty(empty.UnreadGroupCountByCategory);

        await PersistAsync(repository, 1, 101);
        await PersistAsync(repository, 2, 101);
        await PersistAsync(repository, 3, null, UserId, UserId + 1);
        await PersistAsync(repository, 4, 101, tenantId: TenantId + 1);
        var readGroup = await PersistAsync(repository, 5, 102);
        var deletedGroup = await PersistAsync(repository, 6, 103);
        await PersistAsync(repository, 7, 104);
        await repository.MarkGroupsAsReadAsync(TenantId, UserId, [readGroup], NowUtc.AddMinutes(1));
        await repository.DeleteGroupAsync(TenantId, UserId, deletedGroup, NowUtc.AddMinutes(2));
        var blockedAt = NowUtc.AddMinutes(3);
        var suppressed = await repository.SuppressBlockedActorsAsync(TenantId, UserId, [5007], blockedAt);
        Assert.Equal(1, suppressed.AffectedRows);
        await db.Updateable<NotificationInboxGroup>()
            .SetColumns(group => group.UnreadOccurrenceCount == 1L)
            .Where(group => group.Id == deletedGroup)
            .ExecuteCommandAsync();

        var selects = CaptureSelects(db);
        var summary = await repository.GetSummaryAsync(TenantId, UserId);
        var summarySql = Assert.Single(selects);
        Assert.Contains("NotificationInboxState", summarySql, StringComparison.OrdinalIgnoreCase);
        Assert.Contains("NotificationInboxGroup", summarySql, StringComparison.OrdinalIgnoreCase);
        Assert.Contains("GROUP BY", summarySql, StringComparison.OrdinalIgnoreCase);
        Assert.Contains("COUNT(*)", summarySql, StringComparison.OrdinalIgnoreCase);
        Assert.Equal(9, summary.Revision);
        Assert.Equal(blockedAt, summary.LastChangedAtUtc);
        Assert.Equal(2, summary.UnreadGroupCount);
        Assert.Equal(3, summary.UnreadOccurrenceCount);
        Assert.Equal(2, summary.UnreadGroupCountByCategory.Count);
        Assert.Equal(1, summary.UnreadGroupCountByCategory[NotificationCategory.Reaction]);
        Assert.Equal(1, summary.UnreadGroupCountByCategory[NotificationCategory.System]);

        selects.Clear();
        Assert.Equal(summary.Revision, await repository.GetRevisionAsync(TenantId, UserId));
        var revisionSql = Assert.Single(selects);
        Assert.Contains("Revision", revisionSql, StringComparison.OrdinalIgnoreCase);
        Assert.DoesNotContain("UnreadGroupCount", revisionSql, StringComparison.OrdinalIgnoreCase);
        Assert.DoesNotContain("NotificationInboxGroup", revisionSql, StringComparison.OrdinalIgnoreCase);

        var readAt = NowUtc.AddMinutes(4);
        await repository.MarkAllAsReadAsync(TenantId, UserId, null, readAt);
        empty = await repository.GetSummaryAsync(TenantId, UserId);
        Assert.Equal(10, empty.Revision);
        Assert.Equal(readAt, empty.LastChangedAtUtc);
        Assert.Equal(0, empty.UnreadGroupCount);
        Assert.Equal(0, empty.UnreadOccurrenceCount);
        Assert.Empty(empty.UnreadGroupCountByCategory);

        await db.Insertable(new[]
        {
            CreateHistoricalGroup(101, "Legacy", 3_000_000_000L),
            CreateHistoricalGroup(102, "legacy", 2),
            CreateHistoricalGroup(103, "Legacy", 4)
        }).ExecuteCommandAsync();
        var historical = await repository.GetSummaryAsync(TenantId, UserId + 2);
        Assert.Equal(0, historical.Revision);
        Assert.Equal(DateTime.UnixEpoch, historical.LastChangedAtUtc);
        Assert.Equal(3, historical.UnreadGroupCount);
        Assert.Equal(3_000_000_006L, historical.UnreadOccurrenceCount);
        Assert.Equal(2, historical.UnreadGroupCountByCategory.Count);
        Assert.Equal(2, historical.UnreadGroupCountByCategory["Legacy"]);
        Assert.Equal(1, historical.UnreadGroupCountByCategory["legacy"]);
    }

    private static async Task VerifyInboxAsync(ConnectionConfig config)
    {
        using var scope = CreateScope(config);
        var db = InitializeSchema(scope);
        var repository = CreateRepository(scope);
        var firstReaction = await PersistAsync(repository, 1, 101);
        var system = await PersistAsync(repository, 2, null);
        var secondReaction = await PersistAsync(repository, 3, 102);
        var byDescendingId = new[] { firstReaction, system, secondReaction }.OrderDescending().ToArray();
        var service = CreateService(repository);

        Action? beforeSummary = null;
        var selects = CaptureSelects(db, sql =>
        {
            if (sql.Contains("CategoryGroupCount", StringComparison.Ordinal) && beforeSummary is { } change)
            {
                beforeSummary = null;
                change();
            }
        });
        var first = await service.GetInboxAsync(TenantId, UserId, new NotificationInboxQueryDto { PageSize = 1 });
        Assert.Equal(byDescendingId[0], Assert.Single(first.VoItems).VoGroupId);
        Assert.Equal(3, first.VoSummary.VoRevision);
        Assert.NotNull(first.VoNextCursor);
        Assert.Contains("Revision", selects[0], StringComparison.OrdinalIgnoreCase);
        Assert.DoesNotContain("UnreadGroupCount", selects[0], StringComparison.OrdinalIgnoreCase);
        Assert.Single(selects, sql => sql.Contains("CategoryGroupCount", StringComparison.Ordinal));
        var second = await service.GetInboxAsync(TenantId, UserId,
            new NotificationInboxQueryDto { PageSize = 1, Cursor = first.VoNextCursor });
        Assert.Equal(byDescendingId[1], Assert.Single(second.VoItems).VoGroupId);
        Assert.NotNull(second.VoNextCursor);
        var third = await service.GetInboxAsync(TenantId, UserId,
            new NotificationInboxQueryDto { PageSize = 1, Cursor = second.VoNextCursor });
        Assert.Equal(byDescendingId[2], Assert.Single(third.VoItems).VoGroupId);
        Assert.Null(third.VoNextCursor);

        var filtered = await service.GetInboxAsync(TenantId, UserId,
            new NotificationInboxQueryDto { Category = NotificationCategory.Reaction, OnlyUnread = true });
        Assert.Equal(2, filtered.VoItems.Count);
        Assert.Equal(3, filtered.VoSummary.VoUnreadGroupCount);
        Assert.Equal(1, filtered.VoSummary.VoUnreadGroupCountByCategory[NotificationCategory.System]);
        var (legacyItems, total) = await service.GetUserNotificationsAsync(TenantId, UserId,
            new NotificationListQueryDto { Type = NotificationType.PostLiked, PageIndex = 2, PageSize = 1, OnlyUnread = true });
        Assert.Equal(2, total);
        Assert.Equal(Math.Min(firstReaction, secondReaction), Assert.Single(legacyItems).VoId);
        var legacySummary = await service.GetUnreadCountDetailAsync(TenantId, UserId);
        Assert.Equal(3, legacySummary.UnreadCount);
        Assert.Equal(2, legacySummary.UnreadCountByType![NotificationCategory.Reaction]);
        Assert.Equal(1, legacySummary.UnreadCountByType[NotificationCategory.System]);

        using var writeScope = CreateScope(config);
        var writer = CreateRepository(writeScope);
        beforeSummary = () => CommitRead(writer, system, NowUtc.AddMinutes(1));
        await AssertCursorFailureAsync(new NotificationInboxQueryDto { PageSize = 1 }, 409, "Notification.CursorExpired");
        selects.Clear();
        await AssertCursorFailureAsync(new NotificationInboxQueryDto { Cursor = first.VoNextCursor }, 409, "Notification.CursorExpired");
        Assert.Single(selects);

        var refreshed = await service.GetInboxAsync(TenantId, UserId, new NotificationInboxQueryDto { PageSize = 1 });
        Assert.Equal(4, refreshed.VoSummary.VoRevision);
        Assert.Equal(2, refreshed.VoSummary.VoUnreadGroupCount);
        Assert.NotNull(refreshed.VoNextCursor);
        Assert.False(refreshed.VoSummary.VoUnreadGroupCountByCategory.ContainsKey(NotificationCategory.System));
        beforeSummary = () => CommitRead(writer, secondReaction, NowUtc.AddMinutes(2));
        await AssertCursorFailureAsync(new NotificationInboxQueryDto { Cursor = refreshed.VoNextCursor }, 409, "Notification.CursorExpired");
        await AssertCursorFailureAsync(new NotificationInboxQueryDto { Cursor = "?" }, 400, "Notification.CursorInvalid");

        async Task AssertCursorFailureAsync(NotificationInboxQueryDto query, int status, string code)
        {
            var failure = await Assert.ThrowsAsync<BusinessException>(() => service.GetInboxAsync(TenantId, UserId, query));
            Assert.Equal(status, failure.StatusCode);
            Assert.Equal(code, failure.ErrorCode);
        }
    }

    private static void CommitRead(NotificationRepository writer, long groupId, DateTime changedAt)
    {
        // SQL 执行回调为同步，在另一连接提交真实仓储写入后再放行当前摘要语句。
        var result = Task.Run(() => writer.MarkGroupsAsReadAsync(TenantId, UserId, [groupId], changedAt))
            .GetAwaiter().GetResult();
        Assert.Equal(1, result.AffectedRows);
    }

    private static List<string> CaptureSelects(ISqlSugarClient db, Action<string>? onSelect = null)
    {
        var selects = new List<string>();
        var config = db.CurrentConnectionConfig;
        db.Aop.OnLogExecuting = (sql, parameters) =>
        {
            PostgreSqlDateTimeParameterNormalizer.Normalize(config, parameters);
            if (sql.TrimStart().StartsWith("SELECT", StringComparison.OrdinalIgnoreCase))
            {
                selects.Add(sql);
                onSelect?.Invoke(sql);
            }
        };
        return selects;
    }

    private static async Task<long> PersistAsync(
        NotificationRepository repository, long id, long? postId, long userId = UserId,
        long? otherUserId = null, long tenantId = TenantId)
    {
        var kind = postId.HasValue ? NotificationType.PostLiked : NotificationType.AccountSecurity;
        var notification = new Notification(new NotificationInitializationOptions(kind, "摘要测试")
        {
            TenantId = tenantId,
            Category = postId.HasValue ? NotificationCategory.Reaction : NotificationCategory.System,
            TemplateKey = $"notification.{kind}",
            TargetKind = postId.HasValue ? NotificationTargetKind.ForumPost : NotificationTargetKind.None,
            TargetDataJson = postId.HasValue ? new NotificationTargetData { PostId = postId.Value }.ToJson() : null,
            OccurredAtUtc = NowUtc
        })
        {
            Id = id, CreateTime = NowUtc, BusinessKey = $"test:inbox:{id}", TriggerId = 5000 + id
        };
        var recipients = new List<NotificationInboxRecipient> { new(userId, false) };
        if (otherUserId.HasValue)
        {
            recipients.Add(new NotificationInboxRecipient(otherUserId.Value, false));
        }

        var change = await repository.PersistAsync(notification, recipients, NowUtc);
        return change.RecipientChanges.Single(item => item.UserId == userId).GroupId;
    }

    private static NotificationInboxGroup CreateHistoricalGroup(long id, string category, long unread) =>
        new()
        {
            Id = id, TenantId = TenantId, UserId = UserId + 2, GroupKey = $"legacy:{id}",
            Category = category, Kind = "legacy", LatestNotificationId = id,
            OccurrenceCount = unread, UnreadOccurrenceCount = unread, DistinctTriggerCount = 1,
            FirstOccurredAtUtc = NowUtc, LastOccurredAtUtc = NowUtc, CreateTime = NowUtc
        };

    private static NotificationService CreateService(NotificationRepository repository)
    {
        var resolver = new Mock<INotificationTargetResolver>(MockBehavior.Strict);
        resolver.Setup(item => item.ResolveAsync(TenantId, UserId, It.IsAny<IReadOnlyCollection<Notification>>()))
            .ReturnsAsync((long _, long _, IReadOnlyCollection<Notification> items) =>
                items.ToDictionary(item => item.Id, _ => new NotificationTargetVo()));
        var interactionPolicy = new Mock<IUserInteractionPolicyService>(MockBehavior.Strict);
        interactionPolicy.Setup(item => item.GetBarrierUserIdsAsync(TenantId, UserId)).ReturnsAsync([]);
        return new NotificationService(repository, Mock.Of<IUserRepository>(), resolver.Object,
            Mock.Of<INotificationPushService>(), interactionPolicy.Object, TimeProvider.System);
    }

    private static ISqlSugarClient InitializeSchema(SqlSugarScope scope)
    {
        var db = scope.GetConnectionScope("message");
        db.CodeFirst.InitTables<Notification>();
        db.CodeFirst.InitTables<UserNotification, NotificationInboxGroup, NotificationInboxState>();
        return db;
    }

    private static NotificationRepository CreateRepository(SqlSugarScope scope) =>
        new(new UnitOfWorkManage(scope, NullLogger<UnitOfWorkManage>.Instance));

    private static SqlSugarScope CreateScope(ConnectionConfig config) =>
        config.DbType == DbType.PostgreSQL
            ? PostgreSqlIntegrationSqlSugarFactory.CreateScope(config)
            : new SqlSugarScope(config);

    private static ConnectionConfig CreateConfig(DbType provider, string connectionString) =>
        new()
        {
            ConfigId = "message", DbType = provider, ConnectionString = connectionString,
            IsAutoCloseConnection = true, InitKeyType = InitKeyType.Attribute
        };

    private static async Task RunSqliteAsync(Func<ConnectionConfig, Task> verify)
    {
        var path = Path.Combine(Path.GetTempPath(), $"radish-inbox-summary-{Guid.NewGuid():N}.db");
        try
        {
            await verify(CreateConfig(DbType.Sqlite, $"Data Source={path};Pooling=False"));
        }
        finally
        {
            File.Delete(path);
        }
    }
}
