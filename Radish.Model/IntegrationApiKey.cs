using Radish.Model.Root;
using SqlSugar;

namespace Radish.Model;

public static class IntegrationApiKeyAccess
{
    public const string WikiCatalogScope = "wiki.catalog.read";
    public const string AuthenticationScheme = "IntegrationApiKey";
    public const string WikiCatalogPolicy = "IntegrationWikiCatalog";
    public const string AuthenticationClaim = "radish:integration-scope";
    public const string ApplicationClaim = "radish:integration-application";
}

[SugarTable("IntegrationApiKeyPolicy")]
public sealed class IntegrationApiKeyPolicy
{
    [SugarColumn(IsPrimaryKey = true, Length = 100)]
    public string Id { get; set; } = string.Empty;
    public bool IsEnabled { get; set; }
    public long Revision { get; set; }
    public long WindowMinute { get; set; }
    public int UsedInWindow { get; set; }
}

[SugarTable("IntegrationApiKeyCredential")]
[SugarIndex("idx_integration_api_key_application", nameof(ApplicationId), OrderByType.Asc, nameof(ExpiresAtUtc), OrderByType.Desc)]
public sealed class IntegrationApiKeyCredential
{
    [SugarColumn(IsPrimaryKey = true, Length = 40)]
    public string Id { get; set; } = string.Empty;
    [SugarColumn(Length = 100)]
    public string ApplicationId { get; set; } = string.Empty;
    [SugarColumn(Length = 48)]
    public string ValidationKeyId { get; set; } = string.Empty;
    [SugarColumn(Length = 64)]
    public string SecretHash { get; set; } = string.Empty;
    public long PolicyRevision { get; set; }
    public long Revision { get; set; }
    public DateTime CreatedAtUtc { get; set; }
    public DateTime ExpiresAtUtc { get; set; }
    [SugarColumn(IsNullable = true)]
    public DateTime? RetiresAtUtc { get; set; }
    [SugarColumn(IsNullable = true)]
    public DateTime? RevokedAtUtc { get; set; }
}

public enum IntegrationApiKeyAction
{
    Enable,
    Disable,
    Issue,
    Rotate,
    Revoke
}

[SugarTable("IntegrationApiKeyAudit")]
[SugarIndex("idx_integration_api_key_audit_application", nameof(ApplicationId), OrderByType.Asc, nameof(Id), OrderByType.Desc)]
public sealed class IntegrationApiKeyAudit : RootEntityTKey<long>
{
    [SugarColumn(Length = 100)]
    public string ApplicationId { get; set; } = string.Empty;
    [SugarColumn(Length = 40, IsNullable = true)]
    public string? KeyId { get; set; }
    [SugarColumn(Length = 40, IsNullable = true)]
    public string? ReplacementKeyId { get; set; }
    public IntegrationApiKeyAction Action { get; set; }
    public long OperatorId { get; set; }
    [SugarColumn(Length = 500)]
    public string Reason { get; set; } = string.Empty;
    public DateTime OccurredAtUtc { get; set; }
}
