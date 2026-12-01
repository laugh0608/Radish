using Radish.Model;
using SqlSugar;

namespace Radish.DbMigrate;

/// <summary>将论坛列表已有的普通索引扩展为可覆盖启用状态的索引。</summary>
internal sealed class ForumPostListCoveringIndexMigration : ISchemaMigration
{
    private const string IndexName = "idx_post_forum_list";
    private static readonly (string Name, bool Descending)[] TargetKeys =
    [
        (nameof(Post.TenantId), false),
        (nameof(Post.IsDeleted), false),
        (nameof(Post.IsPublished), false),
        (nameof(Post.IsTop), true),
        (nameof(Post.CreateTime), true),
        (nameof(Post.IsEnabled), false)
    ];

    public static ForumPostListCoveringIndexMigration Instance { get; } = new();
    public string MigrationId => "20261201_025_forum_post_list_covering_index";
    public string Scope => "Main";
    public string Description => "将论坛帖子列表索引扩展为覆盖启用状态";
    public string ChecksumSource =>
        "20261201_025_forum_post_list_covering_index|Main|idx_post_forum_list|" +
        "TenantId:asc,IsDeleted:asc,IsPublished:asc,IsTop:desc,CreateTime:desc,IsEnabled:asc|btree-v1";

    public void Apply(ISqlSugarClient db, IServiceProvider services)
    {
        var target = ResolveTarget(db) ?? throw new InvalidOperationException(
            $"无法迁移 {IndexName}，Post 表或索引键列不存在。");
        var existing = ReadIndex(db, target.Schema);
        if (Matches(existing, target.Table, target.Keys) && existing[0].IndexName == IndexName)
        {
            return;
        }

        if (existing.Count != 0)
        {
            var legacyKeys = target.Keys[..^1];
            var legacyAscendingKeys = legacyKeys.Select(key => (key.Name, false)).ToArray();
            if (!Matches(existing, target.Table, legacyKeys) && !Matches(existing, target.Table, legacyAscendingKeys))
            {
                throw new InvalidOperationException($"{IndexName} 的历史索引定义异常，无法安全替换。");
            }

            db.Ado.ExecuteCommand($"DROP INDEX {Qualify(target.Schema, existing[0].IndexName)}");
        }

        var keys = string.Join(", ", target.Keys.Select(key => $"{Quote(key.Name)} {(key.Descending ? "DESC" : "ASC")}"));
        if (db.CurrentConnectionConfig.DbType == DbType.Sqlite)
        {
            db.Ado.ExecuteCommand($"CREATE INDEX {Qualify(target.Schema, IndexName)} ON {Quote(target.Table)} ({keys})");
        }
        else
        {
            db.Ado.ExecuteCommand($"CREATE INDEX {Quote(IndexName)} ON {Qualify(target.Schema, target.Table)} USING btree ({keys})");
        }
    }

    public IReadOnlyList<string> Verify(ISqlSugarClient db, IServiceProvider services)
    {
        var target = ResolveTarget(db);
        if (target == null)
        {
            return [$"无法验证 {IndexName}，Post 表或索引键列不存在。"];
        }

        var actual = ReadIndex(db, target.Schema);
        if (actual.Count == 0)
        {
            return [$"Post 缺少索引 {IndexName}。"];
        }

        return Matches(actual, target.Table, target.Keys) && actual[0].IndexName == IndexName
            ? []
            : [$"{IndexName} 的索引归属、列序、排序方向或普通索引属性不符。"];
    }

    private static IndexTarget? ResolveTarget(ISqlSugarClient db)
    {
        var schema = db.CurrentConnectionConfig.DbType switch
        {
            DbType.Sqlite => "main",
            DbType.PostgreSQL => db.Ado.GetString("SELECT current_schema()"),
            _ => throw new NotSupportedException($"{IndexName} 只支持 SQLite 和 PostgreSQL。")
        };
        var entity = db.EntityMaintenance.GetEntityInfo<Post>();
        var table = DatabaseIdentifierResolver.ResolveTable(db, entity.DbTableName);
        if (table == null || string.IsNullOrWhiteSpace(schema))
        {
            return null;
        }

        var columns = db.DbMaintenance.GetColumnInfosByTableName(table, false);
        var keys = new List<(string Name, bool Descending)>(TargetKeys.Length);
        foreach (var (property, descending) in TargetKeys)
        {
            var configuredName = entity.Columns.Single(column => column.PropertyName == property).DbColumnName;
            var physicalName = columns.FirstOrDefault(column => column.DbColumnName == configuredName)?.DbColumnName
                ?? columns.SingleOrDefault(column => string.Equals(
                    column.DbColumnName, configuredName, StringComparison.OrdinalIgnoreCase))?.DbColumnName;
            if (physicalName == null)
            {
                return null;
            }

            keys.Add((physicalName, descending));
        }

        return new IndexTarget(schema, table, keys.ToArray());
    }

    private static List<IndexKey> ReadIndex(ISqlSugarClient db, string schema)
    {
        var indexName = new SugarParameter("@indexName", IndexName);
        if (db.CurrentConnectionConfig.DbType == DbType.Sqlite)
        {
            return db.Ado.SqlQuery<IndexKey>("""
                SELECT entry.name AS IndexName, entry.tbl_name AS TableName, key_column.name AS ColumnName,
                       COALESCE(key_column.[desc], -1) AS Direction,
                       CASE WHEN index_info.origin = 'c' AND index_info.[unique] = 0
                                 AND index_info.partial = 0 AND key_column.coll = 'BINARY' COLLATE NOCASE
                            THEN 1 ELSE 0 END AS IsOrdinary
                FROM main.sqlite_schema entry
                LEFT JOIN pragma_index_list(entry.tbl_name, 'main') index_info
                       ON entry.type = 'index' AND index_info.name = entry.name
                LEFT JOIN pragma_index_xinfo(entry.name, 'main') key_column
                       ON entry.type = 'index' AND key_column.[key] = 1
                WHERE entry.name = @indexName COLLATE NOCASE AND entry.type IN ('index', 'table', 'view')
                ORDER BY key_column.seqno
                """, indexName);
        }

        return db.Ado.SqlQuery<IndexKey>("""
            SELECT entry.relname AS "IndexName", indexed_table.relname AS "TableName",
                   column_info.attname AS "ColumnName",
                   CASE key_column.flags WHEN 0 THEN 0 WHEN 3 THEN 1 ELSE -1 END AS "Direction",
                   CASE WHEN entry.relkind = 'i' AND method.amname = 'btree'
                             AND index_info.indisvalid AND index_info.indisready AND index_info.indislive
                             AND NOT index_info.indisunique AND NOT index_info.indisexclusion
                             AND index_info.indpred IS NULL AND index_info.indexprs IS NULL
                             AND index_info.indnatts = index_info.indnkeyatts
                        THEN 1 ELSE 0 END AS "IsOrdinary"
            FROM pg_class entry
            JOIN pg_namespace index_schema ON index_schema.oid = entry.relnamespace
            LEFT JOIN pg_index index_info ON index_info.indexrelid = entry.oid
            LEFT JOIN pg_class indexed_table ON indexed_table.oid = index_info.indrelid
            LEFT JOIN pg_am method ON method.oid = entry.relam
            LEFT JOIN LATERAL unnest(index_info.indkey::smallint[], index_info.indoption::smallint[])
                   WITH ORDINALITY AS key_column(attnum, flags, position) ON true
            LEFT JOIN pg_attribute column_info
                   ON column_info.attrelid = indexed_table.oid AND column_info.attnum = key_column.attnum
            WHERE index_schema.nspname = @schema AND lower(entry.relname) = @indexName
            ORDER BY entry.relname, key_column.position
            """, new SugarParameter("@schema", schema), indexName);
    }

    private static bool Matches(List<IndexKey> rows, string table, (string Name, bool Descending)[] keys) =>
        rows.Count == keys.Length &&
        rows.All(row => row.IsOrdinary == 1 && row.TableName == table && row.IndexName == rows[0].IndexName) &&
        rows.Zip(keys).All(pair =>
            pair.First.ColumnName == pair.Second.Name &&
            pair.First.Direction == (pair.Second.Descending ? 1 : 0));

    private static string Qualify(string schema, string name) => $"{Quote(schema)}.{Quote(name)}";

    private static string Quote(string name) => $"\"{name.Replace("\"", "\"\"", StringComparison.Ordinal)}\"";

    private sealed record IndexTarget(string Schema, string Table, (string Name, bool Descending)[] Keys);

    private sealed class IndexKey
    {
        public string IndexName { get; set; } = string.Empty;
        public string? TableName { get; set; }
        public string? ColumnName { get; set; }
        public int Direction { get; set; }
        public int IsOrdinary { get; set; }
    }
}
