using Radish.Model;
using SqlSugar;

namespace Radish.DbMigrate;

internal sealed class AcceptedAnswerBadgeSchemaMigration : ISchemaMigration
{
    public static AcceptedAnswerBadgeSchemaMigration Instance { get; } = new();
    public string MigrationId => "20261207_027_accepted_answer_badge";
    public string Scope => "Main";
    public string Description => "登记首次公开回答获采纳规则与授予来源";
    public string ChecksumSource => "20261207_027_accepted_answer_badge|Main|rule-2-cutoff-v1|grant-acceptance-source-v1";

    public void Apply(ISqlSugarClient db, IServiceProvider services)
    {
        db.CodeFirst.InitTables<CommunityBadgeAnswerSource>();
        if (!db.Queryable<CommunityBadgeRule>().Any(rule => rule.Id == CommunityBadgeRule.FirstPublicAcceptedAnswerId))
        {
            db.Insertable(new CommunityBadgeRule
            {
                Id = CommunityBadgeRule.FirstPublicAcceptedAnswerId,
                IsEnabled = true,
                EnabledSinceUtc = DateTime.UtcNow,
                Revision = 1
            }).ExecuteCommand();
        }
    }

    public IReadOnlyList<string> Verify(ISqlSugarClient db, IServiceProvider services)
    {
        var issues = new List<string>();
        var entity = db.EntityMaintenance.GetEntityInfo<CommunityBadgeAnswerSource>();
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
                rule.Id == CommunityBadgeRule.FirstPublicAcceptedAnswerId && rule.Revision > 0))
            issues.Add("缺少首次公开回答获采纳规则。");
        return issues;
    }
}
