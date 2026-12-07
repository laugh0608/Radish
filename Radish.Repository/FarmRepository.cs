using Radish.IRepository;
using Radish.Model;
using Radish.Repository.Base;
using Radish.Repository.UnitOfWorks;
using SqlSugar;

namespace Radish.Repository;

public sealed class FarmRepository(IUnitOfWorkManage unitOfWork) : BaseRepository<FarmPlot>(unitOfWork), IFarmRepository
{
    public async Task<FarmState?> GetStateAsync(long tenantId, long userId)
    {
        var state = await DbProtectedClient.Queryable<FarmPlot, FarmInventory, FarmInventory>(
                (plot, seed, crop) => new JoinQueryInfos(
                    JoinType.Left, seed.TenantId == plot.TenantId && seed.UserId == plot.UserId &&
                                   seed.ItemKey == FarmRadishRecipe.SeedKey,
                    JoinType.Left, crop.TenantId == plot.TenantId && crop.UserId == plot.UserId &&
                                   crop.ItemKey == FarmRadishRecipe.CropKey))
            .ClearFilter()
            .Where((plot, seed, crop) => plot.TenantId == tenantId && plot.UserId == userId &&
                                        plot.PlotNumber == FarmPlot.FirstPlotNumber)
            .Select((plot, seed, crop) => new { Plot = plot, Seeds = (long?)seed.Quantity, Crops = (long?)crop.Quantity })
            .FirstAsync();
        return state == null ? null : new FarmState(state.Plot, state.Seeds ?? 0, state.Crops ?? 0);
    }

    public async Task LockPlotAsync(long plotId, long tenantId, long userId)
    {
        var db = DbProtectedClient;
        var entity = db.EntityMaintenance.GetEntityInfo<FarmPlot>();
        var table = RepositorySqlHelper.GetTableIdentifier(db, entity);
        var columns = new[]
        {
            nameof(FarmPlot.Id), nameof(FarmPlot.TenantId), nameof(FarmPlot.UserId), nameof(FarmPlot.PlotNumber),
            nameof(FarmPlot.Revision), nameof(FarmPlot.RecipeVersion), nameof(FarmPlot.CropYield), nameof(FarmPlot.SeedYield)
        }.Select(name => RepositorySqlHelper.GetColumnIdentifier(db, entity, name)).ToArray();

        // 首条写语句在 SQLite 取得写锁，在 PostgreSQL 通过同一块地的唯一键串行化。
        var changed = await db.Ado.ExecuteCommandAsync($"""
            INSERT INTO {table} ({string.Join(", ", columns)})
            VALUES (@id, @tenantId, @userId, @plotNumber, 0, 0, 0, 0)
            ON CONFLICT ({columns[1]}, {columns[2]}, {columns[3]})
            DO UPDATE SET {columns[3]} = EXCLUDED.{columns[3]}
            """, new SugarParameter("@id", plotId), new SugarParameter("@tenantId", tenantId),
            new SugarParameter("@userId", userId), new SugarParameter("@plotNumber", FarmPlot.FirstPlotNumber));
        if (changed != 1)
            throw new InvalidOperationException("无法锁定农场地块。");
    }

    public async Task<FarmAction?> GetActionAsync(long tenantId, long userId, string operationId) =>
        await DbProtectedClient.Queryable<FarmAction>().ClearFilter().FirstAsync(item =>
            item.TenantId == tenantId && item.UserId == userId && item.OperationId == operationId);

    public async Task<bool> UpdatePlotAsync(FarmPlot plot, long expectedRevision) =>
        await DbProtectedClient.Updateable(plot)
            .UpdateColumns(item => new
            {
                item.Revision, item.CropKey, item.PlantedAtUtc, item.ReadyAtUtc,
                item.RecipeVersion, item.CropYield, item.SeedYield
            })
            .Where(item => item.Id == plot.Id && item.TenantId == plot.TenantId && item.UserId == plot.UserId &&
                           item.Revision == expectedRevision)
            .ExecuteCommandAsync() == 1;

    public async Task SetInventoryAsync(long tenantId, long userId, string itemKey, long quantity)
    {
        var db = DbProtectedClient;
        var inventory = await db.Queryable<FarmInventory>().ClearFilter().FirstAsync(item =>
            item.TenantId == tenantId && item.UserId == userId && item.ItemKey == itemKey);

        var changed = inventory == null
            ? await db.Insertable(new FarmInventory
            {
                Id = SnowFlakeSingle.Instance.NextId(),
                TenantId = tenantId,
                UserId = userId,
                ItemKey = itemKey,
                Quantity = quantity
            }).ExecuteCommandAsync()
            : await db.Updateable<FarmInventory>()
                .SetColumns(item => item.Quantity == quantity)
                .Where(item => item.Id == inventory.Id && item.TenantId == tenantId && item.UserId == userId)
                .ExecuteCommandAsync();

        if (changed != 1)
            throw new InvalidOperationException("更新农场库存失败。");
    }

    public async Task AddActionAsync(FarmAction action)
    {
        if (await DbProtectedClient.Insertable(action).ExecuteCommandAsync() != 1)
            throw new InvalidOperationException("写入农场操作流水失败。");
    }
}
