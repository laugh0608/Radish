namespace Radish.Model.ViewModels;

public sealed record IntegrationApiKeyPolicyVo(
    bool VoAvailable, bool VoApplicationEligible, bool VoEnabled, long VoRevision, string VoScope, int VoRequestsPerMinute,
    IReadOnlyList<IntegrationApiKeyCredentialVo> VoKeys, IReadOnlyList<IntegrationApiKeyAuditVo> VoAudit);

public sealed record IntegrationApiKeyCredentialVo(
    string VoKeyId, long VoRevision, DateTime VoCreatedAtUtc, DateTime VoExpiresAtUtc,
    DateTime? VoRetiresAtUtc, DateTime? VoRevokedAtUtc, string VoState);

public sealed record IntegrationApiKeyIssuedVo(IntegrationApiKeyCredentialVo VoKey, string VoSecret);

public sealed record IntegrationApiKeyAuditVo(
    long VoId, string? VoKeyId, string? VoReplacementKeyId, string VoAction,
    long VoOperatorId, string VoReason, DateTime VoOccurredAtUtc);

public sealed record IntegrationWikiCatalogItemVo(
    string VoSlug, string VoTitle, string? VoSummary, int VoVersion, DateTime? VoPublishedAt, DateTime? VoModifiedAt);
