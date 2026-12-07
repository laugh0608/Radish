using Radish.Model;
using SqlSugar;

namespace Radish.DbMigrate;

internal sealed class IntegrationApiKeySchemaMigration : ISchemaMigration
{
    public static IntegrationApiKeySchemaMigration Instance { get; } = new();
    public string MigrationId => "20261207_029_integration_api_key";
    public string Scope => "Main";
    public string Description => "建立第三方 API Key 授权、凭据、应用限流和审计表";
    public string ChecksumSource => "20261207_029_integration_api_key|Main|policy-window-v1|credential-hmac-v1|audit-v1";

    public void Apply(ISqlSugarClient db, IServiceProvider services) =>
        db.CodeFirst.InitTables<IntegrationApiKeyPolicy, IntegrationApiKeyCredential, IntegrationApiKeyAudit>();

    public IReadOnlyList<string> Verify(ISqlSugarClient db, IServiceProvider services)
    {
        var issues = new List<string>();
        CheckTable<IntegrationApiKeyPolicy>(db, issues);
        CheckTable<IntegrationApiKeyCredential>(db, issues);
        CheckTable<IntegrationApiKeyAudit>(db, issues);
        return issues;
    }

    private static void CheckTable<TEntity>(ISqlSugarClient db, List<string> issues)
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
    }
}
