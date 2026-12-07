using Radish.Model;
using SqlSugar;

namespace Radish.DbMigrate;

internal sealed class CommunityBadgeSchemaMigration : ISchemaMigration
{
    public static CommunityBadgeSchemaMigration Instance { get; } = new();
    public string MigrationId => "20261207_026_community_badges";
    public string Scope => "Main";
    public string Description => "建立社区徽章规则、唯一授予和审计历史";
    public string ChecksumSource => "20261207_026_community_badges|Main|rule-cutoff-v1|grant-owner-unique-v1|action-v1";

    public void Apply(ISqlSugarClient db, IServiceProvider services)
    {
        db.CodeFirst.InitTables<CommunityBadgeRule, CommunityBadgeGrant, CommunityBadgeAction>();
        if (!db.Queryable<CommunityBadgeRule>().Any(item => item.Id == CommunityBadgeRule.FirstPublicTopicId))
        {
            db.Insertable(new CommunityBadgeRule
            {
                Id = CommunityBadgeRule.FirstPublicTopicId,
                IsEnabled = true,
                EnabledSinceUtc = DateTime.UtcNow,
                Revision = 1
            }).ExecuteCommand();
        }
    }

    public IReadOnlyList<string> Verify(ISqlSugarClient db, IServiceProvider services)
    {
        var issues = new List<string>();
        VerifyTable<CommunityBadgeRule>(db, issues);
        var grantTable = VerifyTable<CommunityBadgeGrant>(db, issues);
        var actionTable = VerifyTable<CommunityBadgeAction>(db, issues);
        if (grantTable != null && !HasIndex(db, grantTable, "idx_community_badge_grant_owner", true, "tenantid,userid,badgekey"))
            issues.Add("社区徽章授予唯一索引缺失或定义不符。");
        if (actionTable != null && !HasIndex(db, actionTable, "idx_community_badge_action_user", false, "tenantid,userid,id"))
            issues.Add("社区徽章审计索引缺失或定义不符。");
        if (issues.Count == 0 && !db.Queryable<CommunityBadgeRule>().Any(item =>
            item.Id == CommunityBadgeRule.FirstPublicTopicId && item.Revision > 0))
        {
            issues.Add("缺少首次公开发帖规则。");
        }
        return issues;
    }

    private static string? VerifyTable<TEntity>(ISqlSugarClient db, List<string> issues)
    {
        var entity = db.EntityMaintenance.GetEntityInfo<TEntity>();
        var table = DatabaseIdentifierResolver.ResolveTable(db, entity.DbTableName);
        if (table == null)
        {
            issues.Add($"缺少表 {entity.DbTableName}。");
            return null;
        }
        foreach (var column in entity.Columns.Where(column => !column.IsIgnore))
        {
            if (DatabaseIdentifierResolver.ResolveColumn(db, table, column.DbColumnName) == null)
                issues.Add($"缺少列 {table}.{column.DbColumnName}。");
        }
        return table;
    }

    private static bool HasIndex(ISqlSugarClient db, string table, string index, bool unique, string columns)
    {
        var query = db.CurrentConnectionConfig.DbType switch
        {
            DbType.Sqlite => """
                SELECT count(*) FROM pragma_index_list(@table)
                WHERE lower(name) = @indexName AND [unique] = @isUnique AND partial = 0
                  AND @columns = (SELECT lower(group_concat(name, ','))
                                  FROM (SELECT name FROM pragma_index_info(@indexName) ORDER BY seqno))
                """,
            DbType.PostgreSQL => """
                SELECT count(*) FROM (
                    SELECT ix.indexrelid FROM pg_index ix
                    JOIN pg_class t ON t.oid = ix.indrelid
                    JOIN pg_namespace ns ON ns.oid = t.relnamespace
                    JOIN pg_class i ON i.oid = ix.indexrelid
                    JOIN LATERAL unnest(ix.indkey) WITH ORDINALITY AS ord(attnum, n) ON true
                    JOIN pg_attribute a ON a.attrelid = t.oid AND a.attnum = ord.attnum
                    WHERE ns.nspname = current_schema() AND t.relname = @table AND lower(i.relname) = @indexName
                      AND ix.indisunique = @isUnique AND ix.indisvalid AND ix.indpred IS NULL AND ix.indexprs IS NULL
                    GROUP BY ix.indexrelid
                    HAVING lower(string_agg(a.attname, ',' ORDER BY ord.n)) = @columns
                ) AS matched_indexes
                """,
            _ => throw new NotSupportedException("社区徽章迁移仅支持 SQLite 和 PostgreSQL。")
        };
        return db.Ado.GetInt(query,
            new SugarParameter("@table", table), new SugarParameter("@indexName", index),
            new SugarParameter("@isUnique", unique), new SugarParameter("@columns", columns)) == 1;
    }
}
