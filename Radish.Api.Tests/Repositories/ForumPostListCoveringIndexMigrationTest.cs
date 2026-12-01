using System;
using System.Linq;
using System.Threading.Tasks;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging.Abstractions;
using Microsoft.Extensions.Options;
using Radish.Api.Tests.TestCollections;
using Radish.Common.CoreTool;
using Radish.Common.HttpContextTool;
using Radish.Common.OptionTool;
using Radish.Common.TimeTool;
using Radish.DbMigrate;
using Radish.Extension.SqlSugarExtension;
using Radish.Model;
using Radish.Repository;
using Radish.Repository.UnitOfWorks;
using SqlSugar;
using Xunit;

namespace Radish.Api.Tests.Repositories;

[Collection(PostgreSqlIntegrationCollection.CollectionName)]
public sealed class ForumPostListCoveringIndexMigrationTest
{
    private const string IndexName = "idx_post_forum_list";
    private const string LegacyColumns = "TenantId, IsDeleted, IsPublished, IsTop DESC, CreateTime DESC";
    private const string CoveringColumns = LegacyColumns + ", IsEnabled";
    private static readonly ForumPostListCoveringIndexMigration Migration = ForumPostListCoveringIndexMigration.Instance;

    [Fact]
    public async Task CurrentSchemaAndLegacyDefinitions_ShouldKeepForumResultsOnSqlite()
    {
        using var scope = CreateSqliteScope();
        await CheckIndexDefinitionsAndForumResultsAsync(scope);
    }

    [Fact]
    public async Task Ledger_ShouldApplyPendingAndVerifyWithoutRepairingDriftOnSqlite()
    {
        using var scope = CreateSqliteScope();
        await CheckLedgerAsync(scope);
    }

    [Fact]
    [Trait("Database", "PostgreSQL")]
    public Task CurrentSchemaAndLegacyDefinitions_ShouldKeepForumResultsOnPostgreSql() =>
        TemporaryPostgreSqlDatabase.RunAsync(async connectionString =>
        {
            using var scope = CreatePostgreSqlScope(connectionString);
            await CheckIndexDefinitionsAndForumResultsAsync(scope);
        });

    [Fact]
    [Trait("Database", "PostgreSQL")]
    public Task Ledger_ShouldApplyPendingAndVerifyWithoutRepairingDriftOnPostgreSql() =>
        TemporaryPostgreSqlDatabase.RunAsync(async connectionString =>
        {
            using var scope = CreatePostgreSqlScope(connectionString);
            await CheckLedgerAsync(scope);
        });

    private static async Task CheckIndexDefinitionsAndForumResultsAsync(SqlSugarScope scope)
    {
        var db = scope.GetConnectionScope("main");
        var currentUser = new TestUser();
        using var services = new ServiceCollection().AddSingleton<ICurrentUserAccessor>(currentUser).BuildServiceProvider();
        db.CodeFirst.InitTables<Post>();
        Assert.Empty(Migration.Verify(db, services));
        var currentDefinition = ReadIndexDefinition(db);
        Migration.Apply(db, services);
        Assert.Equal(currentDefinition, ReadIndexDefinition(db));
        var otherIndexes = ReadOtherIndexDefinitions(db);
        Assert.Contains(otherIndexes, index => index.Contains("idx_post_forum_category_list", StringComparison.Ordinal));
        Assert.Contains(otherIndexes, index => index.Contains("idx_post_public_id", StringComparison.Ordinal));

        db.Insertable(new[]
        {
            CreatePost(1, 0), CreatePost(2, 0, pinned: true), CreatePost(3, 9),
            CreatePost(4, 9, pinned: true), CreatePost(5, 10, pinned: true),
            CreatePost(6, 0, deleted: true), CreatePost(7, 9, enabled: false),
            CreatePost(8, 0, published: false)
        }).ExecuteCommand();

        var wasBuilt = App.IsBuild;
        App.IsBuild = true;
        var previousServices = App.RootServices;
        services.ConfigureApplication();
        try
        {
            var repository = new PostRepository(new UnitOfWorkManage(scope, NullLogger<UnitOfWorkManage>.Instance));
            foreach (var legacyColumns in new[] { LegacyColumns, LegacyColumns.Replace(" DESC", "", StringComparison.Ordinal), null })
            {
                db.Ado.ExecuteCommand($"DROP INDEX {IndexName}");
                if (legacyColumns != null)
                {
                    CreateIndex(db, legacyColumns);
                }

                Assert.Single(Migration.Verify(db, services));
                await AssertForumPagesAsync(repository, currentUser);
                Migration.Apply(db, services);
                Assert.Empty(Migration.Verify(db, services));
                Assert.Equal(otherIndexes, ReadOtherIndexDefinitions(db));
                var upgradedDefinition = ReadIndexDefinition(db);
                Migration.Apply(db, services);
                Assert.Equal(upgradedDefinition, ReadIndexDefinition(db));
                await AssertForumPagesAsync(repository, currentUser);
            }
        }
        finally
        {
            previousServices.ConfigureApplication();
            App.IsBuild = wasBuilt;
        }

        foreach (var unexpectedCreate in new[]
        {
            $"CREATE UNIQUE INDEX {IndexName} ON Post ({LegacyColumns})",
            $"CREATE INDEX {IndexName} ON Post ({CoveringColumns}) WHERE IsEnabled",
            $"CREATE INDEX {IndexName} ON Post ({CoveringColumns.Replace("CreateTime DESC", "CreateTime ASC", StringComparison.Ordinal)})",
            $"CREATE INDEX {IndexName} ON Post ({LegacyColumns}, (NOT IsEnabled))",
        })
        {
            db.Ado.ExecuteCommand($"DROP INDEX {IndexName}");
            db.Ado.ExecuteCommand(unexpectedCreate);
            AssertRejectedWithoutReplacement(db, services);
        }

        if (db.CurrentConnectionConfig.DbType == DbType.PostgreSQL)
        {
            db.Ado.ExecuteCommand($"DROP INDEX {IndexName}");
            db.Ado.ExecuteCommand($"CREATE INDEX {IndexName} ON Post ({LegacyColumns}) INCLUDE (IsEnabled)");
            AssertRejectedWithoutReplacement(db, services);
        }

        db.Ado.ExecuteCommand($"DROP INDEX {IndexName}");
        db.Ado.ExecuteCommand("CREATE TABLE other_forum_table (TenantId bigint)");
        db.Ado.ExecuteCommand($"CREATE INDEX {IndexName} ON other_forum_table (TenantId)");
        AssertRejectedWithoutReplacement(db, services);
    }

    private static async Task CheckLedgerAsync(SqlSugarScope scope)
    {
        var db = scope.GetConnectionScope("main");
        foreach (var entity in DbMigrateEntityRegistry.GetEntityTypesForConfig("Main"))
        {
            db.CodeFirst.InitTables(entity);
        }

        var scopes = new[] { "main" };
        var configuration = new ConfigurationBuilder().Build();
        using var services = new ServiceCollection()
            .AddSingleton<ISqlSugarClient>(scope)
            .AddSingleton(TimeProvider.System)
            .AddSingleton(new BusinessCalendar(TimeProvider.System, Options.Create(new TimeOptions { DefaultTimeZoneId = "Asia/Shanghai" })))
            .BuildServiceProvider();
        SchemaMigrationLedger.EnsureBaseline(scope, TimeProvider.System, scopes);
        SchemaMigrationLedger.ApplyPending(scope, services, scopes);
        Assert.Empty(SchemaMigrationLedger.VerifyApplied(scope, services, scopes));

        var migrationId = Migration.MigrationId;
        db.Deleteable<SchemaMigrationRecord>().Where(row => row.MigrationId == migrationId).ExecuteCommand();
        db.Ado.ExecuteCommand($"DROP INDEX {IndexName}");
        CreateIndex(db, LegacyColumns);
        var legacyDefinition = ReadIndexDefinition(db);
        Assert.False(Assert.Single(SchemaMigrationLedger.Inspect(scope, scopes), row => row.MigrationId == migrationId).Applied);

        var config = db.CurrentConnectionConfig;
        db.Aop.OnLogExecuting = (sql, parameters) =>
        {
            PostgreSqlDateTimeParameterNormalizer.Normalize(config, parameters);
            if (sql.StartsWith("CREATE INDEX", StringComparison.Ordinal) && sql.Contains(IndexName, StringComparison.Ordinal))
            {
                throw new InvalidOperationException("Injected failure while creating the covering index");
            }
        };
        try
        {
            var failure = Assert.Throws<InvalidOperationException>(() => SchemaMigrationLedger.ApplyPending(scope, services, scopes));
            Assert.Contains("Injected failure", failure.Message, StringComparison.Ordinal);
        }
        finally
        {
            db.Aop.OnLogExecuting = (_, parameters) => PostgreSqlDateTimeParameterNormalizer.Normalize(config, parameters);
        }

        Assert.Equal(legacyDefinition, ReadIndexDefinition(db));
        Assert.False(Assert.Single(SchemaMigrationLedger.Inspect(scope, scopes), row => row.MigrationId == migrationId).Applied);
        await DbMigrateRunner.EnsureBusinessSchemaAsync(services, configuration, "Test", scope, "main", scopes);
        await DbMigrateRunner.EnsureBusinessSchemaAsync(services, configuration, "Test", scope, "main", scopes);
        Assert.Empty(SchemaMigrationLedger.VerifyApplied(scope, services, scopes));
        Assert.Equal(1, db.Queryable<SchemaMigrationRecord>().Count(row => row.MigrationId == migrationId));

        db.Ado.ExecuteCommand($"DROP INDEX {IndexName}");
        CreateIndex(db, LegacyColumns);
        Assert.Single(SchemaMigrationLedger.VerifyApplied(scope, services, scopes), issue => issue.Contains(IndexName, StringComparison.Ordinal));
        await Assert.ThrowsAsync<InvalidOperationException>(() => DbMigrateRunner.EnsureBusinessSchemaAsync(services, configuration, "Test", scope, "main", scopes));
        Assert.Equal(legacyDefinition, ReadIndexDefinition(db));
    }

    private static async Task AssertForumPagesAsync(PostRepository repository, TestUser user)
    {
        user.TenantId = 0;
        var shared = await repository.QueryForumPostPageAsync(null, null, null, null, null, 1, 2, "newest");
        Assert.Equal(2, shared.totalCount);
        Assert.Equal(new long[] { 2, 1 }, shared.data.Select(post => post.Id));

        user.TenantId = 9;
        var first = await repository.QueryForumPostPageAsync(null, null, null, null, null, 1, 2, "newest");
        var second = await repository.QueryForumPostPageAsync(null, null, null, null, null, 2, 2, "newest");
        Assert.Equal(4, first.totalCount);
        Assert.Equal(4, second.totalCount);
        Assert.Equal(new long[] { 4, 2 }, first.data.Select(post => post.Id));
        Assert.Equal(new long[] { 3, 1 }, second.data.Select(post => post.Id));
    }

    private static Post CreatePost(long id, long tenantId, bool pinned = false, bool deleted = false, bool enabled = true, bool published = true)
    {
        var time = new DateTime(2026, 12, 1, 0, 0, 0, DateTimeKind.Utc).AddMinutes(id);
        return new Post
        {
            Id = id, TenantId = tenantId, IsTop = pinned, IsDeleted = deleted, IsEnabled = enabled, IsPublished = published,
            Title = $"Post {id}", CreateTime = time, PublishTime = time
        };
    }

    private static void AssertRejectedWithoutReplacement(ISqlSugarClient db, IServiceProvider services)
    {
        var unexpected = ReadIndexDefinition(db);
        Assert.Single(Migration.Verify(db, services));
        Assert.Throws<InvalidOperationException>(() => Migration.Apply(db, services));
        Assert.Equal(unexpected, ReadIndexDefinition(db));
    }

    private static void CreateIndex(ISqlSugarClient db, string columns) =>
        db.Ado.ExecuteCommand($"CREATE INDEX {IndexName} ON Post ({columns})");

    private static string ReadIndexDefinition(ISqlSugarClient db) => db.Ado.GetString(
        db.CurrentConnectionConfig.DbType == DbType.Sqlite
            ? $"SELECT sql FROM sqlite_schema WHERE type = 'index' AND name = '{IndexName}'"
            : $"SELECT indexdef FROM pg_indexes WHERE schemaname = current_schema() AND indexname = '{IndexName}'");

    private static string[] ReadOtherIndexDefinitions(ISqlSugarClient db) =>
        db.Ado.SqlQuery<string>(db.CurrentConnectionConfig.DbType == DbType.Sqlite
                ? $"SELECT sql FROM sqlite_schema WHERE tbl_name = 'Post' AND type = 'index' AND sql IS NOT NULL AND name <> '{IndexName}' ORDER BY name"
                : $"SELECT indexdef FROM pg_indexes WHERE schemaname = current_schema() AND tablename = 'post' AND indexname <> '{IndexName}' ORDER BY indexname")
            .ToArray();

    private static SqlSugarScope CreateSqliteScope() => new(new ConnectionConfig
    {
        ConfigId = "main", ConnectionString = "Data Source=:memory:", DbType = DbType.Sqlite,
        IsAutoCloseConnection = false, InitKeyType = InitKeyType.Attribute
    });

    private static SqlSugarScope CreatePostgreSqlScope(string connectionString) => PostgreSqlIntegrationSqlSugarFactory.CreateScope(new ConnectionConfig
    {
        ConfigId = "main", ConnectionString = connectionString, DbType = DbType.PostgreSQL,
        IsAutoCloseConnection = true, InitKeyType = InitKeyType.Attribute
    });

    private sealed class TestUser : ICurrentUserAccessor
    {
        public long TenantId { get; set; }
        public CurrentUser Current => new() { TenantId = TenantId };
    }
}
