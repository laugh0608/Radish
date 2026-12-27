using Radish.Model;
using SqlSugar;

namespace Radish.DbMigrate;

internal sealed class WikiContributionBadgeSchemaMigration : ISchemaMigration
{
    public static WikiContributionBadgeSchemaMigration Instance { get; } = new();
    public string MigrationId => "20261207_028_wiki_contribution_badge";
    public string Scope => "Main";
    public string Description => "登记首次公开 Wiki 贡献徽章及获批来源";
    public string ChecksumSource => "20261207_028_wiki_contribution_badge|Main|rule-3-cutoff-v1|grant-wiki-review-source-v1";

    public void Apply(ISqlSugarClient db, IServiceProvider services)
    {
        db.CodeFirst.InitTables<CommunityBadgeWikiSource>();
        if (!db.Queryable<CommunityBadgeRule>().Any(rule => rule.Id == CommunityBadgeRule.FirstPublicWikiContributionId))
        {
            db.Insertable(new CommunityBadgeRule
            {
                Id = CommunityBadgeRule.FirstPublicWikiContributionId,
                IsEnabled = true,
                EnabledSinceUtc = DateTime.UtcNow,
                Revision = 1
            }).ExecuteCommand();
        }
    }

    public IReadOnlyList<string> Verify(ISqlSugarClient db, IServiceProvider services)
    {
        var issues = new List<string>();
        var entity = db.EntityMaintenance.GetEntityInfo<CommunityBadgeWikiSource>();
        var table = DatabaseIdentifierResolver.ResolveTable(db, entity.DbTableName);
        if (table == null)
            issues.Add($"缺少表 {entity.DbTableName}。");
        else
        {
            foreach (var column in entity.Columns.Where(column => !column.IsIgnore))
            {
                if (DatabaseIdentifierResolver.ResolveColumn(db, table, column.DbColumnName) == null)
                    issues.Add($"缺少列 {table}.{column.DbColumnName}。");
            }
        }

        if (DatabaseIdentifierResolver.ResolveTable(db, nameof(CommunityBadgeRule)) == null ||
            !db.Queryable<CommunityBadgeRule>().Any(rule =>
                rule.Id == CommunityBadgeRule.FirstPublicWikiContributionId && rule.Revision > 0))
            issues.Add("缺少首次公开 Wiki 贡献规则。");
        return issues;
    }
}
