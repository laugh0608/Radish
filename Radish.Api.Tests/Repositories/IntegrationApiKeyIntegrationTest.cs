using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Security.Cryptography;
using System.Text.Json;
using System.Threading.Tasks;
using Castle.DynamicProxy;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging.Abstractions;
using Microsoft.Extensions.Options;
using Moq;
using Radish.Api.Tests.TestCollections;
using Radish.Common.Exceptions;
using Radish.Common.OptionTool;
using Radish.DbMigrate;
using Radish.Extension.AopExtension;
using Radish.IService;
using Radish.Model;
using Radish.Repository;
using Radish.Repository.UnitOfWorks;
using Radish.Service;
using SqlSugar;
using Xunit;

namespace Radish.Api.Tests.Repositories;

[Collection(PostgreSqlIntegrationCollection.CollectionName)]
public sealed class IntegrationApiKeyIntegrationTest
{
    private const string ApplicationId = "WikiCatalogSync";
    private const long OperatorId = 20001;

    [Fact]
    public async Task ApiKeyLifecycle_ShouldKeepAuthorizationAndQuotaConsistentOnSqlite()
    {
        var path = Path.Combine(Path.GetTempPath(), $"radish-api-key-{Guid.NewGuid():N}.db");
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
    public Task ApiKeyLifecycle_ShouldKeepAuthorizationAndQuotaConsistentOnPostgreSql() =>
        TemporaryPostgreSqlDatabase.RunAsync(connection => VerifyAsync(DbType.PostgreSQL, connection));

    private static async Task VerifyAsync(DbType type, string connection)
    {
        using var provider = new ServiceCollection().BuildServiceProvider();
        using var db = CreateScope();
        var migration = IntegrationApiKeySchemaMigration.Instance;
        Assert.NotEmpty(migration.Verify(db, provider));
        migration.Apply(db, provider);
        migration.Apply(db, provider);
        Assert.Empty(migration.Verify(db, provider));

        var eligible = true;
        var directory = new Mock<IIntegrationApplicationDirectory>();
        directory.Setup(item => item.IsEligibleAsync(ApplicationId, It.IsAny<System.Threading.CancellationToken>()))
            .ReturnsAsync(() => eligible);
        var options = Options.Create(new IntegrationApiKeyOptions
        {
            Enabled = true,
            RequestsPerMinute = 3,
            ActiveValidationKeyId = "test",
            ValidationKeys = new Dictionary<string, string> { ["test"] = Convert.ToBase64String(RandomNumberGenerator.GetBytes(32)) }
        });
        var clock = new TestClock(new DateTimeOffset(2026, 12, 7, 10, 0, 0, TimeSpan.Zero));
        var service = CreateService(db);
        var before = await service.GetPolicyAsync(0, ApplicationId);
        Assert.False(before.VoEnabled);
        Assert.Equal(IntegrationApiKeyAccess.WikiCatalogScope, before.VoScope);
        Assert.Equal(403, (await Assert.ThrowsAsync<BusinessException>(() =>
            service.SetPolicyAsync(9, OperatorId, ApplicationId, new(true, 0, "grant")))).StatusCode);
        await service.SetPolicyAsync(0, OperatorId, ApplicationId, new(true, 0, "grant"));
        var first = await service.IssueAsync(0, OperatorId, ApplicationId, new(1, 1, "sync first"));
        var second = await service.IssueAsync(0, OperatorId, ApplicationId, new(1, 1, "sync second"));
        var stored = await db.Queryable<IntegrationApiKeyCredential>().InSingleAsync(first.VoKey.VoKeyId);
        Assert.Equal(64, stored.SecretHash.Length);
        Assert.DoesNotContain(first.VoSecret, JsonSerializer.Serialize(stored));
        Assert.DoesNotContain(first.VoSecret, JsonSerializer.Serialize(await service.GetPolicyAsync(0, ApplicationId)));
        Assert.Equal(IntegrationApiKeyAuthenticationStatus.Invalid, (await CheckAsync("invalid")).Status);
        Assert.Equal(IntegrationApiKeyAuthenticationStatus.Invalid, (await CheckAsync(first.VoSecret[..^1] +
            (first.VoSecret[^1] == 'A' ? 'B' : 'A'))).Status);
        Assert.Equal(400, (await Assert.ThrowsAsync<BusinessException>(() =>
            service.IssueAsync(0, OperatorId, ApplicationId, new(1, 1, first.VoSecret)))).StatusCode);

        var parallel = await Task.WhenAll(Enumerable.Range(0, 7).Select(index => CheckAsync(index % 2 == 0 ? first.VoSecret : second.VoSecret)));
        Assert.Equal(3, parallel.Count(result => result.Status == IntegrationApiKeyAuthenticationStatus.Accepted));
        Assert.Equal(4, parallel.Count(result => result.Status == IntegrationApiKeyAuthenticationStatus.RateLimited));
        Assert.All(parallel.Where(result => result.Status == IntegrationApiKeyAuthenticationStatus.RateLimited),
            result => Assert.Equal(60, result.RetryAfterSeconds));

        clock.Advance(TimeSpan.FromMinutes(1));
        var rotated = await service.RotateAsync(0, OperatorId, ApplicationId, first.VoKey.VoKeyId, new(1, 10, 1, 1, "rotate"));
        Assert.Equal(IntegrationApiKeyAuthenticationStatus.Accepted, (await CheckAsync(first.VoSecret)).Status);
        Assert.Equal(IntegrationApiKeyAuthenticationStatus.Accepted, (await CheckAsync(rotated.VoSecret)).Status);
        Assert.Equal(409, (await Assert.ThrowsAsync<BusinessException>(() =>
            service.RotateAsync(0, OperatorId, ApplicationId, first.VoKey.VoKeyId, new(1, 10, 1, 1, "stale")))).StatusCode);
        clock.Advance(TimeSpan.FromMinutes(10));
        Assert.Equal(IntegrationApiKeyAuthenticationStatus.Invalid, (await CheckAsync(first.VoSecret)).Status);
        Assert.Equal(IntegrationApiKeyAuthenticationStatus.Accepted, (await CheckAsync(rotated.VoSecret)).Status);
        await service.RevokeAsync(0, OperatorId, ApplicationId, rotated.VoKey.VoKeyId, new(1, "operator revoked"));
        Assert.Equal(IntegrationApiKeyAuthenticationStatus.Invalid, (await CheckAsync(rotated.VoSecret)).Status);

        eligible = false;
        Assert.Equal(IntegrationApiKeyAuthenticationStatus.Forbidden, (await CheckAsync(second.VoSecret)).Status);
        eligible = true;
        Assert.Equal(IntegrationApiKeyAuthenticationStatus.Accepted, (await CheckAsync(second.VoSecret)).Status);
        await service.SetPolicyAsync(0, OperatorId, ApplicationId, new(false, 1, "disable"));
        Assert.Equal(IntegrationApiKeyAuthenticationStatus.Forbidden, (await CheckAsync(second.VoSecret)).Status);
        await service.SetPolicyAsync(0, OperatorId, ApplicationId, new(true, 2, "resume"));
        Assert.Equal(IntegrationApiKeyAuthenticationStatus.Forbidden, (await CheckAsync(second.VoSecret)).Status);
        var reissued = await service.IssueAsync(0, OperatorId, ApplicationId, new(1, 3, "new authorization"));
        clock.Advance(TimeSpan.FromDays(1));
        Assert.Equal(IntegrationApiKeyAuthenticationStatus.Invalid, (await CheckAsync(reissued.VoSecret)).Status);

        var after = await service.GetPolicyAsync(0, ApplicationId);
        Assert.Equal(8, after.VoAudit.Count);
        Assert.DoesNotContain(rotated.VoSecret, JsonSerializer.Serialize(after));
        Assert.Equal("Revoked", Assert.Single(after.VoKeys, key => key.VoKeyId == rotated.VoKey.VoKeyId).VoState);

        SqlSugarScope CreateScope()
        {
            var config = new ConnectionConfig
            {
                ConfigId = "main", DbType = type, ConnectionString = connection,
                IsAutoCloseConnection = true, InitKeyType = InitKeyType.Attribute
            };
            return type == DbType.PostgreSQL ? PostgreSqlIntegrationSqlSugarFactory.CreateScope(config) : new SqlSugarScope(config);
        }

        IIntegrationApiKeyService CreateService(SqlSugarScope scope)
        {
            var unit = new UnitOfWorkManage(scope, NullLogger<UnitOfWorkManage>.Instance);
            var target = new IntegrationApiKeyService(new IntegrationApiKeyRepository(unit), directory.Object,
                new IntegrationApiKeySecretHasher(options), options, clock);
            return new ProxyGenerator().CreateInterfaceProxyWithTarget<IIntegrationApiKeyService>(target, new TranAop(unit));
        }

        async Task<IntegrationApiKeyAuthenticationResult> CheckAsync(string secret)
        {
            using var worker = CreateScope();
            return await CreateService(worker).AuthenticateAsync(secret, TestContext.Current.CancellationToken);
        }
    }

    private sealed class TestClock(DateTimeOffset now) : TimeProvider
    {
        private DateTimeOffset _now = now;
        public override DateTimeOffset GetUtcNow() => _now;
        public void Advance(TimeSpan duration) => _now += duration;
    }
}
