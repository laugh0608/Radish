using Radish.Model;

namespace Radish.IRepository;

public interface IIntegrationApiKeyRepository
{
    Task<IntegrationApiKeyPolicy?> GetPolicyAsync(string applicationId);
    Task<bool> TryCreatePolicyAsync(IntegrationApiKeyPolicy policy);
    Task<bool> UpdatePolicyAsync(IntegrationApiKeyPolicy policy, long expectedRevision);
    Task<bool> LockEnabledPolicyAsync(string applicationId, long revision);
    Task<IntegrationApiKeyCredential?> GetCredentialAsync(string keyId);
    Task<IReadOnlyList<IntegrationApiKeyCredential>> ListCredentialsAsync(string applicationId);
    Task AddCredentialAsync(IntegrationApiKeyCredential credential);
    Task<bool> UpdateCredentialAsync(IntegrationApiKeyCredential credential, long expectedRevision);
    Task AddAuditAsync(IntegrationApiKeyAudit audit);
    Task<IReadOnlyList<IntegrationApiKeyAudit>> ListAuditAsync(string applicationId);
    Task<bool> TryConsumeQuotaAsync(string applicationId, long revision, long minute, int limit);
}
