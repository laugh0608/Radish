using SqlSugar;

namespace Radish.DbMigrate;

internal static class SchemaIndexVerifier
{
    public static bool HasIndex(ISqlSugarClient db, string table, string index, bool unique, string columns)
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
            _ => throw new NotSupportedException("索引验证仅支持 SQLite 和 PostgreSQL。")
        };
        return db.Ado.GetInt(query,
            new SugarParameter("@table", table), new SugarParameter("@indexName", index),
            new SugarParameter("@isUnique", unique), new SugarParameter("@columns", columns)) == 1;
    }
}
