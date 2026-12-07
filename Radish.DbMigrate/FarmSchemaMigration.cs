using Radish.Model;
using SqlSugar;

namespace Radish.DbMigrate;

internal sealed class FarmSchemaMigration : ISchemaMigration
{
    public static FarmSchemaMigration Instance { get; } = new();
    public string MigrationId => "20261207_030_farm_first_loop";
    public string Scope => "Main";
    public string Description => "建立农场地块、独立库存和幂等操作流水";
    public string ChecksumSource => "20261207_030_farm_first_loop|Main|plot-snapshot-v1|inventory-v1|action-idempotency-v1";

    public void Apply(ISqlSugarClient db, IServiceProvider services) =>
        db.CodeFirst.InitTables<FarmPlot, FarmInventory, FarmAction>();

    public IReadOnlyList<string> Verify(ISqlSugarClient db, IServiceProvider services)
    {
        var issues = new List<string>();
        CheckTable<FarmPlot>(db, issues, "idx_farm_plot_owner", "tenantid,userid,plotnumber");
        CheckTable<FarmInventory>(db, issues, "idx_farm_inventory_owner_item", "tenantid,userid,itemkey");
        CheckTable<FarmAction>(db, issues, "idx_farm_action_owner_operation", "tenantid,userid,operationid");
        return issues;
    }

    private static void CheckTable<TEntity>(ISqlSugarClient db, List<string> issues, string index, string indexColumns)
    {
        var entity = db.EntityMaintenance.GetEntityInfo<TEntity>();
        var table = DatabaseIdentifierResolver.ResolveTable(db, entity.DbTableName);
        if (table == null)
        {
            issues.Add($"缺少表 {entity.DbTableName}。");
            return;
        }

        var columns = db.DbMaintenance.GetColumnInfosByTableName(table, false);
        foreach (var expected in entity.Columns.Where(column => !column.IsIgnore))
        {
            var column = columns.FirstOrDefault(item =>
                string.Equals(item.DbColumnName, expected.DbColumnName, StringComparison.OrdinalIgnoreCase));
            if (column == null || expected.IsPrimarykey && !column.IsPrimarykey)
                issues.Add($"缺少列 {table}.{expected.DbColumnName} 或其主键约束。");
        }
        if (!SchemaIndexVerifier.HasIndex(db, table, index, true, indexColumns))
            issues.Add($"缺少唯一索引 {index} 或其定义不符。");
    }
}
