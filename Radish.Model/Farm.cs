using Radish.Model.Root;
using Radish.Model.Tenants;
using SqlSugar;

namespace Radish.Model;

public static class FarmRadishRecipe
{
    public const int Version = 1;
    public const int GrowSeconds = 300;
    public const int CropYield = 2;
    public const int SeedYield = 1;
    public const string SeedKey = "radish-seed";
    public const string CropKey = "radish";
}

public enum FarmActionKind
{
    ClaimSeed = 1,
    Plant,
    Harvest
}

[SugarTable("FarmPlot")]
[SugarIndex("idx_farm_plot_owner", nameof(TenantId), OrderByType.Asc,
    nameof(UserId), OrderByType.Asc, nameof(PlotNumber), OrderByType.Asc, IsUnique = true)]
public sealed class FarmPlot : RootEntityTKey<long>, ITenantEntity
{
    public const int FirstPlotNumber = 1;
    public long TenantId { get; set; }
    public long UserId { get; set; }
    public int PlotNumber { get; set; }
    public long Revision { get; set; }
    [SugarColumn(Length = 40, IsNullable = true)]
    public string? CropKey { get; set; }
    [SugarColumn(IsNullable = true)]
    public DateTime? PlantedAtUtc { get; set; }
    [SugarColumn(IsNullable = true)]
    public DateTime? ReadyAtUtc { get; set; }
    public int RecipeVersion { get; set; }
    public int CropYield { get; set; }
    public int SeedYield { get; set; }
}

[SugarTable("FarmInventory")]
[SugarIndex("idx_farm_inventory_owner_item", nameof(TenantId), OrderByType.Asc,
    nameof(UserId), OrderByType.Asc, nameof(ItemKey), OrderByType.Asc, IsUnique = true)]
public sealed class FarmInventory : RootEntityTKey<long>, ITenantEntity
{
    public long TenantId { get; set; }
    public long UserId { get; set; }
    [SugarColumn(Length = 40)]
    public string ItemKey { get; set; } = string.Empty;
    public long Quantity { get; set; }
}

[SugarTable("FarmAction")]
[SugarIndex("idx_farm_action_owner_operation", nameof(TenantId), OrderByType.Asc,
    nameof(UserId), OrderByType.Asc, nameof(OperationId), OrderByType.Asc, IsUnique = true)]
public sealed class FarmAction : RootEntityTKey<long>, ITenantEntity
{
    public long TenantId { get; set; }
    public long UserId { get; set; }
    [SugarColumn(Length = 32)]
    public string OperationId { get; set; } = string.Empty;
    public FarmActionKind Kind { get; set; }
    public long ExpectedRevision { get; set; }
    public long ResultRevision { get; set; }
    public int SeedDelta { get; set; }
    public int CropDelta { get; set; }
    public DateTime OccurredAtUtc { get; set; }
}

public sealed record FarmState(FarmPlot Plot, long SeedCount, long CropCount);
