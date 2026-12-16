using Radish.Common.AttributeTool;
using Radish.Common.Exceptions;
using Radish.IRepository;
using Radish.IService;
using Radish.Model;
using Radish.Model.DtoModels;
using Radish.Model.ViewModels;
using SqlSugar;

namespace Radish.Service;

public sealed class FarmService(IFarmRepository farms, TimeProvider timeProvider) : IFarmService
{
    public async Task<FarmVo> GetMineAsync(long tenantId, long userId)
    {
        EnsureOwner(tenantId, userId);
        var state = await farms.GetStateAsync(tenantId, userId);
        return ToFarmVo(state, UtcNow());
    }

    [UseTran]
    public async Task<FarmMutationVo> ApplyAsync(long tenantId, long userId, FarmActionKind kind, FarmMutationDto request)
    {
        EnsureOwner(tenantId, userId);
        if (request.OperationId == Guid.Empty || request.ExpectedRevision < 0 || !Enum.IsDefined(kind))
            throw new BusinessException("农场操作参数无效。", 400, "Farm.InvalidRequest");

        await farms.LockPlotAsync(SnowFlakeSingle.Instance.NextId(), tenantId, userId);
        var state = await farms.GetStateAsync(tenantId, userId)
            ?? throw new InvalidOperationException("农场地块已锁定，但无法读取状态。");
        var operationId = request.OperationId.ToString("N");
        var previous = await farms.GetActionAsync(tenantId, userId, operationId);
        var now = UtcNow();
        if (previous != null)
        {
            if (previous.Kind != kind || previous.ExpectedRevision != request.ExpectedRevision)
                throw Conflict("该操作标识已用于另一项请求。", "OperationReused");
            return new FarmMutationVo(ToFarmVo(state, now), ToActionVo(previous));
        }

        var plot = state.Plot;
        if (plot.Revision != request.ExpectedRevision)
            throw Conflict("农场状态已变化，请刷新后重试。", "StateChanged");

        var (seedDelta, cropDelta) = ApplyToPlot(state, kind, now);
        plot.Revision = checked(plot.Revision + 1);
        if (!await farms.UpdatePlotAsync(plot, request.ExpectedRevision))
            throw Conflict("农场状态已变化，请刷新后重试。", "StateChanged");

        var seedCount = checked(state.SeedCount + seedDelta);
        var cropCount = checked(state.CropCount + cropDelta);
        if (seedDelta != 0)
            await farms.SetInventoryAsync(tenantId, userId, FarmRadishRecipe.SeedKey, seedCount);
        if (cropDelta != 0)
            await farms.SetInventoryAsync(tenantId, userId, FarmRadishRecipe.CropKey, cropCount);

        var action = new FarmAction
        {
            Id = SnowFlakeSingle.Instance.NextId(),
            TenantId = tenantId,
            UserId = userId,
            OperationId = operationId,
            Kind = kind,
            ExpectedRevision = request.ExpectedRevision,
            ResultRevision = plot.Revision,
            SeedDelta = seedDelta,
            CropDelta = cropDelta,
            OccurredAtUtc = now
        };
        await farms.AddActionAsync(action);
        return new FarmMutationVo(ToFarmVo(new FarmState(plot, seedCount, cropCount), UtcNow()), ToActionVo(action));
    }

    private static (int SeedDelta, int CropDelta) ApplyToPlot(FarmState state, FarmActionKind kind, DateTime now)
    {
        var plot = state.Plot;
        switch (kind)
        {
            case FarmActionKind.ClaimSeed:
                if (plot.CropKey != null || state.SeedCount != 0)
                    throw Conflict("地块为空且库存没有种子时才可领取。", "SeedClaimUnavailable");
                return (1, 0);
            case FarmActionKind.Plant:
                if (plot.CropKey != null || state.SeedCount < 1)
                    throw Conflict("播种需要空地和一颗萝卜种。", "PlantUnavailable");
                plot.CropKey = FarmRadishRecipe.CropKey;
                plot.PlantedAtUtc = now;
                plot.ReadyAtUtc = now.AddSeconds(FarmRadishRecipe.GrowSeconds);
                plot.RecipeVersion = FarmRadishRecipe.Version;
                plot.CropYield = FarmRadishRecipe.CropYield;
                plot.SeedYield = FarmRadishRecipe.SeedYield;
                return (-1, 0);
            case FarmActionKind.Harvest:
                if (plot.CropKey == null || plot.ReadyAtUtc == null || plot.ReadyAtUtc > now)
                    throw Conflict("萝卜成熟后才可收获。", "HarvestUnavailable");
                var yields = (plot.SeedYield, plot.CropYield);
                plot.CropKey = null;
                plot.PlantedAtUtc = null;
                plot.ReadyAtUtc = null;
                plot.RecipeVersion = 0;
                plot.CropYield = 0;
                plot.SeedYield = 0;
                return yields;
            default:
                throw new ArgumentOutOfRangeException(nameof(kind));
        }
    }

    private static FarmVo ToFarmVo(FarmState? state, DateTime now)
    {
        var plot = state?.Plot;
        var plantedAt = AsUtc(plot?.PlantedAtUtc);
        var readyAt = AsUtc(plot?.ReadyAtUtc);
        var plotState = plot?.CropKey == null ? "Empty" : readyAt <= now ? "Ready" : "Growing";
        var growSeconds = plantedAt is { } start && readyAt is { } end ? (int)(end - start).TotalSeconds : FarmRadishRecipe.GrowSeconds;
        return new FarmVo(plot?.Revision ?? 0, plotState, plot?.CropKey, now, plantedAt, readyAt, growSeconds,
            state?.SeedCount ?? 0, state?.CropCount ?? 0);
    }

    private static FarmActionVo ToActionVo(FarmAction action) =>
        new(action.OperationId, action.Kind.ToString(), action.ResultRevision, action.SeedDelta, action.CropDelta,
            DateTime.SpecifyKind(action.OccurredAtUtc, DateTimeKind.Utc));

    private static DateTime? AsUtc(DateTime? time) => time.HasValue ? DateTime.SpecifyKind(time.Value, DateTimeKind.Utc) : null;

    private DateTime UtcNow() =>
        DateTimeOffset.FromUnixTimeMilliseconds(timeProvider.GetUtcNow().ToUnixTimeMilliseconds()).UtcDateTime;

    private static void EnsureOwner(long tenantId, long userId)
    {
        if (tenantId < 0 || userId <= 0)
            throw new BusinessException("请登录后访问农场。", 401, "Farm.OwnerRequired");
    }

    private static BusinessException Conflict(string message, string code) => new(message, 409, $"Farm.{code}");
}
