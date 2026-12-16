using System;
using System.IO;
using System.Threading.Tasks;
using Castle.DynamicProxy;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging.Abstractions;
using Radish.Api.Tests.TestCollections;
using Radish.Common.Exceptions;
using Radish.DbMigrate;
using Radish.Extension.AopExtension;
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
public sealed class FarmIntegrationTest
{
    private const long UserId = 20001;

    [Fact]
    public async Task FarmCycle_ShouldKeepInventoryAndReceiptsAtomicOnSqlite()
    {
        var path = Path.Combine(Path.GetTempPath(), $"radish-farm-{Guid.NewGuid():N}.db");
        try
        {
            await VerifyCycleAsync(DbType.Sqlite, $"Data Source={path};Pooling=False");
        }
        finally
        {
            File.Delete(path);
        }
    }

    [Fact]
    [Trait("Database", "PostgreSQL")]
    public Task FarmCycle_ShouldKeepInventoryAndReceiptsAtomicOnPostgreSql() =>
        TemporaryPostgreSqlDatabase.RunAsync(connection => VerifyCycleAsync(DbType.PostgreSQL, connection));

    private static async Task VerifyCycleAsync(DbType type, string connection)
    {
        using var services = new ServiceCollection().BuildServiceProvider();
        using var db = CreateScope();
        var migration = FarmSchemaMigration.Instance;
        Assert.Equal(3, migration.Verify(db, services).Count);
        migration.Apply(db, services);
        Assert.Empty(migration.Verify(db, services));

        var clock = new FarmClock(new DateTimeOffset(2026, 12, 7, 10, 0, 0, 123, TimeSpan.Zero));
        var service = CreateService(db, clock);
        var empty = await service.GetMineAsync(0, UserId);
        Assert.Equal(("Empty", 0L, 0L, 0L), (empty.VoPlotState, empty.VoRevision, empty.VoSeedCount, empty.VoCropCount));
        Assert.Equal(0, await db.Queryable<FarmPlot>().CountAsync());
        await AssertConflictAsync(service.ApplyAsync(0, UserId, FarmActionKind.Plant, new(Guid.NewGuid(), 0)), "PlantUnavailable");
        Assert.Equal(0, await db.Queryable<FarmPlot>().CountAsync());

        var claim = new FarmMutationDto(Guid.NewGuid(), 0);
        var claims = await Task.WhenAll(OnIndependentScope(FarmActionKind.ClaimSeed, claim),
            OnIndependentScope(FarmActionKind.ClaimSeed, claim));
        Assert.Equal(claims[0], claims[1]);
        Assert.Equal(1, claims[0].VoFarm.VoSeedCount);
        await AssertConflictAsync(service.ApplyAsync(0, UserId, FarmActionKind.ClaimSeed, new(Guid.NewGuid(), 1)), "SeedClaimUnavailable");
        await AssertConflictAsync(service.ApplyAsync(0, UserId, FarmActionKind.Plant, claim), "OperationReused");

        var planted = await service.ApplyAsync(0, UserId, FarmActionKind.Plant, new(Guid.NewGuid(), 1));
        var growing = await service.GetMineAsync(0, UserId);
        Assert.Equal(planted.VoFarm, growing);
        Assert.Equal(("Growing", 2L, 0L), (growing.VoPlotState, growing.VoRevision, growing.VoSeedCount));
        Assert.Equal(growing.VoPlantedAtUtc?.AddMinutes(5), growing.VoReadyAtUtc);
        Assert.Equal(DateTimeKind.Utc, growing.VoReadyAtUtc?.Kind);
        await AssertConflictAsync(service.ApplyAsync(0, UserId, FarmActionKind.ClaimSeed, new(Guid.NewGuid(), 2)), "SeedClaimUnavailable");

        clock.Advance(TimeSpan.FromMinutes(5) - TimeSpan.FromMilliseconds(1));
        var harvest = new FarmMutationDto(Guid.NewGuid(), 2);
        Assert.Equal("Growing", (await service.GetMineAsync(0, UserId)).VoPlotState);
        await AssertConflictAsync(service.ApplyAsync(0, UserId, FarmActionKind.Harvest, harvest), "HarvestUnavailable");
        clock.Advance(TimeSpan.FromMilliseconds(1));
        Assert.Equal("Ready", (await service.GetMineAsync(0, UserId)).VoPlotState);

        // 模拟库存写入前发生溢出，已更新的地块必须随事务回滚，原操作仍可重试。
        var repo = new FarmRepository(new UnitOfWorkManage(db, NullLogger<UnitOfWorkManage>.Instance));
        await repo.SetInventoryAsync(0, UserId, FarmRadishRecipe.CropKey, long.MaxValue);
        await Assert.ThrowsAsync<OverflowException>(() => service.ApplyAsync(0, UserId, FarmActionKind.Harvest, harvest));
        var afterFailure = await service.GetMineAsync(0, UserId);
        Assert.Equal(("Ready", 2L, 0L, long.MaxValue),
            (afterFailure.VoPlotState, afterFailure.VoRevision, afterFailure.VoSeedCount, afterFailure.VoCropCount));
        Assert.Equal(2, await db.Queryable<FarmAction>().CountAsync());
        await repo.SetInventoryAsync(0, UserId, FarmRadishRecipe.CropKey, 0);

        var harvests = await Task.WhenAll(OnIndependentScope(FarmActionKind.Harvest, harvest),
            OnIndependentScope(FarmActionKind.Harvest, harvest));
        Assert.Equal(harvests[0], harvests[1]);
        var harvested = harvests[0].VoFarm;
        Assert.Equal(("Empty", 3L, 1L, 2L), (harvested.VoPlotState, harvested.VoRevision, harvested.VoSeedCount, harvested.VoCropCount));
        Assert.Null(harvested.VoReadyAtUtc);
        await AssertConflictAsync(service.ApplyAsync(0, UserId, FarmActionKind.Harvest, new(Guid.NewGuid(), 2)), "StateChanged");

        var replayedClaim = await service.ApplyAsync(0, UserId, FarmActionKind.ClaimSeed, claim);
        Assert.Equal(harvested, replayedClaim.VoFarm);
        Assert.Equal(claims[0].VoAction, replayedClaim.VoAction);

        var replanted = await service.ApplyAsync(0, UserId, FarmActionKind.Plant, new(Guid.NewGuid(), 3));
        Assert.Equal(("Growing", 4L, 0L, 2L),
            (replanted.VoFarm.VoPlotState, replanted.VoFarm.VoRevision, replanted.VoFarm.VoSeedCount, replanted.VoFarm.VoCropCount));
        migration.Apply(db, services);
        Assert.Empty(migration.Verify(db, services));
        Assert.Equal(replanted.VoFarm, await service.GetMineAsync(0, UserId));
        Assert.Equal(4, await db.Queryable<FarmAction>().CountAsync());
        Assert.Equal(0, (await service.GetMineAsync(0, UserId + 1)).VoRevision);
        Assert.Equal(0, (await service.GetMineAsync(1, UserId)).VoRevision);
        Assert.Equal(1, (await service.ApplyAsync(1, UserId, FarmActionKind.ClaimSeed, claim)).VoFarm.VoSeedCount);
        Assert.Equal(0, (await service.GetMineAsync(0, UserId)).VoSeedCount);

        clock.Advance(TimeSpan.FromMinutes(5));
        var competingHarvests = await Task.WhenAll(HarvestFromDeviceAsync(), HarvestFromDeviceAsync());
        Assert.Contains(true, competingHarvests);
        Assert.Contains(false, competingHarvests);
        var final = await service.GetMineAsync(0, UserId);
        Assert.Equal(("Empty", 5L, 1L, 4L), (final.VoPlotState, final.VoRevision, final.VoSeedCount, final.VoCropCount));
        Assert.Equal(6, await db.Queryable<FarmAction>().CountAsync());

        SqlSugarScope CreateScope()
        {
            var config = new ConnectionConfig
            {
                ConfigId = "main", DbType = type, ConnectionString = connection,
                IsAutoCloseConnection = true, InitKeyType = InitKeyType.Attribute
            };
            return type == DbType.PostgreSQL ? PostgreSqlIntegrationSqlSugarFactory.CreateScope(config) : new SqlSugarScope(config);
        }

        Task<FarmMutationVo> OnIndependentScope(FarmActionKind kind, FarmMutationDto request) => Task.Run(async () =>
        {
            using var worker = CreateScope();
            return await CreateService(worker, clock).ApplyAsync(0, UserId, kind, request);
        }, TestContext.Current.CancellationToken);

        async Task<bool> HarvestFromDeviceAsync()
        {
            try
            {
                await OnIndependentScope(FarmActionKind.Harvest, new(Guid.NewGuid(), 4));
                return true;
            }
            catch (BusinessException exception) when (exception.StatusCode == 409 && exception.ErrorCode == "Farm.StateChanged")
            {
                return false;
            }
        }
    }

    private static IFarmService CreateService(SqlSugarScope db, TimeProvider clock)
    {
        var unit = new UnitOfWorkManage(db, NullLogger<UnitOfWorkManage>.Instance);
        var service = new FarmService(new FarmRepository(unit), clock);
        return new ProxyGenerator().CreateInterfaceProxyWithTarget<IFarmService>(service, new TranAop(unit));
    }

    private static async Task AssertConflictAsync(Task<FarmMutationVo> action, string code)
    {
        var error = await Assert.ThrowsAsync<BusinessException>(() => action);
        Assert.Equal(409, error.StatusCode);
        Assert.Equal($"Farm.{code}", error.ErrorCode);
    }

    private sealed class FarmClock(DateTimeOffset utcNow) : TimeProvider
    {
        private DateTimeOffset _utcNow = utcNow;
        public override DateTimeOffset GetUtcNow() => _utcNow;
        public void Advance(TimeSpan duration) => _utcNow += duration;
    }
}
