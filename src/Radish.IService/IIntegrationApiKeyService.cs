using Radish.Model.DtoModels;
using Radish.Model.ViewModels;

namespace Radish.IService;

public interface IIntegrationApplicationDirectory
{
    Task<bool> IsEligibleAsync(string applicationId, CancellationToken cancellationToken = default);
}

public enum IntegrationApiKeyAuthenticationStatus
{
    Invalid,
    Forbidden,
    RateLimited,
    Accepted
}

public sealed record IntegrationApiKeyAuthenticationResult(
    IntegrationApiKeyAuthenticationStatus Status, string? ApplicationId = null, int RetryAfterSeconds = 0);

public interface IIntegrationApiKeyService
{
    Task<IntegrationApiKeyPolicyVo> GetPolicyAsync(long tenantId, string applicationId);
    Task SetPolicyAsync(long tenantId, long operatorId, string applicationId, SetIntegrationApiKeyPolicyDto request);
    Task<IntegrationApiKeyIssuedVo> IssueAsync(long tenantId, long operatorId, string applicationId, IssueIntegrationApiKeyDto request);
    Task<IntegrationApiKeyIssuedVo> RotateAsync(
        long tenantId, long operatorId, string applicationId, string keyId, RotateIntegrationApiKeyDto request);
    Task RevokeAsync(long tenantId, long operatorId, string applicationId, string keyId, RevokeIntegrationApiKeyDto request);
    Task<IntegrationApiKeyAuthenticationResult> AuthenticateAsync(string secret, CancellationToken cancellationToken);
}
