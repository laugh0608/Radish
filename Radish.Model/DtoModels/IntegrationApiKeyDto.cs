namespace Radish.Model.DtoModels;

public sealed record SetIntegrationApiKeyPolicyDto(bool Enabled, long ExpectedRevision, string Reason);

public sealed record IssueIntegrationApiKeyDto(int ValidDays, long ExpectedPolicyRevision, string Reason);

public sealed record RotateIntegrationApiKeyDto(
    int ValidDays, int OverlapMinutes, long ExpectedRevision, long ExpectedPolicyRevision, string Reason);

public sealed record RevokeIntegrationApiKeyDto(long ExpectedRevision, string Reason);
