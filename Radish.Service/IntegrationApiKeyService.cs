using Microsoft.Extensions.Options;
using Radish.Common.AttributeTool;
using Radish.Common.Exceptions;
using Radish.Common.OptionTool;
using Radish.IRepository;
using Radish.IService;
using Radish.Model;
using Radish.Model.DtoModels;
using Radish.Model.ViewModels;
using SqlSugar;

namespace Radish.Service;

public sealed class IntegrationApiKeyService(
    IIntegrationApiKeyRepository repository,
    IIntegrationApplicationDirectory applications,
    IntegrationApiKeySecretHasher hasher,
    IOptions<IntegrationApiKeyOptions> configured,
    TimeProvider timeProvider) : IIntegrationApiKeyService
{
    private readonly IntegrationApiKeyOptions _options = configured.Value;

    public async Task<IntegrationApiKeyPolicyVo> GetPolicyAsync(long tenantId, string applicationId)
    {
        EnsureInstanceTenant(tenantId, applicationId);
        var eligible = await applications.IsEligibleAsync(applicationId);
        var policy = await repository.GetPolicyAsync(applicationId);
        var now = timeProvider.GetUtcNow().UtcDateTime;
        var credentials = await repository.ListCredentialsAsync(applicationId);
        var audit = await repository.ListAuditAsync(applicationId);
        return new IntegrationApiKeyPolicyVo(
            _options.Enabled, eligible, policy?.IsEnabled ?? false, policy?.Revision ?? 0,
            IntegrationApiKeyAccess.WikiCatalogScope, _options.RequestsPerMinute,
            credentials.Select(credential => ToVo(credential, policy, eligible && _options.Enabled, now)).ToArray(),
            audit.Select(item => new IntegrationApiKeyAuditVo(item.Id, item.KeyId, item.ReplacementKeyId,
                item.Action.ToString(), item.OperatorId, item.Reason, item.OccurredAtUtc)).ToArray());
    }

    [UseTran]
    public async Task SetPolicyAsync(long tenantId, long operatorId, string applicationId, SetIntegrationApiKeyPolicyDto request)
    {
        EnsureInstanceTenant(tenantId, applicationId);
        var reason = RequireReason(request.Reason);
        if (request.Enabled)
            await EnsureEligibleAsync(applicationId);

        var policy = await repository.GetPolicyAsync(applicationId);
        if ((policy?.Revision ?? 0) != request.ExpectedRevision)
            throw Conflict();
        if ((policy?.IsEnabled ?? false) == request.Enabled)
            return;

        if (policy == null)
        {
            policy = new IntegrationApiKeyPolicy { Id = applicationId, IsEnabled = true, Revision = 1 };
            if (!await repository.TryCreatePolicyAsync(policy))
                throw Conflict();
        }
        else
        {
            policy.IsEnabled = request.Enabled;
            policy.Revision++;
            if (!await repository.UpdatePolicyAsync(policy, request.ExpectedRevision))
                throw Conflict();
        }
        await AuditAsync(applicationId, operatorId, request.Enabled ? IntegrationApiKeyAction.Enable : IntegrationApiKeyAction.Disable, reason);
    }

    [UseTran]
    public async Task<IntegrationApiKeyIssuedVo> IssueAsync(
        long tenantId, long operatorId, string applicationId, IssueIntegrationApiKeyDto request)
    {
        EnsureInstanceTenant(tenantId, applicationId);
        var reason = RequireReason(request.Reason);
        RequireValidDays(request.ValidDays);
        var policy = await RequireWritablePolicyAsync(applicationId, request.ExpectedPolicyRevision);
        var issued = await CreateCredentialAsync(policy, request.ValidDays, timeProvider.GetUtcNow().UtcDateTime);
        await AuditAsync(applicationId, operatorId, IntegrationApiKeyAction.Issue, reason, issued.VoKey.VoKeyId);
        return issued;
    }

    [UseTran]
    public async Task<IntegrationApiKeyIssuedVo> RotateAsync(
        long tenantId, long operatorId, string applicationId, string keyId, RotateIntegrationApiKeyDto request)
    {
        EnsureInstanceTenant(tenantId, applicationId);
        var reason = RequireReason(request.Reason);
        RequireValidDays(request.ValidDays);
        if (request.OverlapMinutes is < 0 or > 60)
            throw new BusinessException("请输入 0 至 60 分钟的重叠期。", 400, "IntegrationApiKey.InvalidOverlap");

        var policy = await RequireWritablePolicyAsync(applicationId, request.ExpectedPolicyRevision);
        var old = await RequireCredentialAsync(applicationId, keyId, request.ExpectedRevision);
        var now = timeProvider.GetUtcNow().UtcDateTime;
        if (old.PolicyRevision != policy.Revision || old.RetiresAtUtc != null || !IsUsable(old, now))
            throw new BusinessException("该密钥当前无法轮换。", 409, "IntegrationApiKey.RotationUnavailable");

        var overlapEndsAt = now.AddMinutes(request.OverlapMinutes);
        old.RetiresAtUtc = old.ExpiresAtUtc < overlapEndsAt ? old.ExpiresAtUtc : overlapEndsAt;
        old.Revision++;
        if (!await repository.UpdateCredentialAsync(old, request.ExpectedRevision))
            throw Conflict();

        var issued = await CreateCredentialAsync(policy, request.ValidDays, now);
        await AuditAsync(applicationId, operatorId, IntegrationApiKeyAction.Rotate, reason, old.Id, issued.VoKey.VoKeyId);
        return issued;
    }

    [UseTran]
    public async Task RevokeAsync(
        long tenantId, long operatorId, string applicationId, string keyId, RevokeIntegrationApiKeyDto request)
    {
        EnsureInstanceTenant(tenantId, applicationId);
        var reason = RequireReason(request.Reason);
        var credential = await RequireCredentialAsync(applicationId, keyId, request.ExpectedRevision);
        if (credential.RevokedAtUtc != null)
            return;

        credential.RevokedAtUtc = timeProvider.GetUtcNow().UtcDateTime;
        credential.Revision++;
        if (!await repository.UpdateCredentialAsync(credential, request.ExpectedRevision))
            throw Conflict();
        await AuditAsync(applicationId, operatorId, IntegrationApiKeyAction.Revoke, reason, credential.Id);
    }

    public async Task<IntegrationApiKeyAuthenticationResult> AuthenticateAsync(string secret, CancellationToken cancellationToken)
    {
        if (!_options.Enabled || IntegrationApiKeySecretHasher.ReadKeyId(secret) is not { } keyId)
            return new(IntegrationApiKeyAuthenticationStatus.Invalid);

        var credential = await repository.GetCredentialAsync(keyId);
        var now = timeProvider.GetUtcNow();
        if (credential == null || !IsUsable(credential, now.UtcDateTime) ||
            !hasher.Matches(credential.ValidationKeyId, credential.SecretHash, secret))
            return new(IntegrationApiKeyAuthenticationStatus.Invalid);

        var policy = await repository.GetPolicyAsync(credential.ApplicationId);
        if (policy is not { IsEnabled: true } || policy.Revision != credential.PolicyRevision ||
            !await applications.IsEligibleAsync(credential.ApplicationId, cancellationToken))
            return new(IntegrationApiKeyAuthenticationStatus.Forbidden);

        var seconds = now.ToUnixTimeSeconds();
        if (await repository.TryConsumeQuotaAsync(policy.Id, policy.Revision, seconds / 60, _options.RequestsPerMinute))
            return new(IntegrationApiKeyAuthenticationStatus.Accepted, policy.Id);

        var latest = await repository.GetPolicyAsync(policy.Id);
        return latest is { IsEnabled: true } && latest.Revision == policy.Revision
            ? new(IntegrationApiKeyAuthenticationStatus.RateLimited, RetryAfterSeconds: 60 - (int)(seconds % 60))
            : new(IntegrationApiKeyAuthenticationStatus.Forbidden);
    }

    private async Task<IntegrationApiKeyPolicy> RequireWritablePolicyAsync(string applicationId, long expectedRevision)
    {
        await EnsureEligibleAsync(applicationId);
        if (!await repository.LockEnabledPolicyAsync(applicationId, expectedRevision))
            throw Conflict();
        return await repository.GetPolicyAsync(applicationId) ?? throw Conflict();
    }

    private async Task EnsureEligibleAsync(string applicationId)
    {
        if (!_options.Enabled || !await applications.IsEligibleAsync(applicationId))
            throw new BusinessException("该应用当前无法启用第三方 API Key。", 403, "IntegrationApiKey.ApplicationUnavailable");
    }

    private async Task<IntegrationApiKeyCredential> RequireCredentialAsync(string applicationId, string keyId, long expectedRevision)
    {
        var credential = await repository.GetCredentialAsync(keyId);
        if (credential == null || credential.ApplicationId != applicationId)
            throw new BusinessException("密钥不存在。", 404, "IntegrationApiKey.NotFound");
        if (credential.Revision != expectedRevision)
            throw Conflict();
        return credential;
    }

    private async Task<IntegrationApiKeyIssuedVo> CreateCredentialAsync(IntegrationApiKeyPolicy policy, int validDays, DateTime now)
    {
        var (keyId, secret, validationKeyId, secretHash) = hasher.Generate();
        var credential = new IntegrationApiKeyCredential
        {
            Id = keyId,
            ApplicationId = policy.Id,
            ValidationKeyId = validationKeyId,
            SecretHash = secretHash,
            PolicyRevision = policy.Revision,
            Revision = 1,
            CreatedAtUtc = now,
            ExpiresAtUtc = now.AddDays(validDays)
        };
        await repository.AddCredentialAsync(credential);
        return new IntegrationApiKeyIssuedVo(ToVo(credential, policy, true, now), secret);
    }

    private Task AuditAsync(
        string applicationId, long operatorId, IntegrationApiKeyAction action,
        string reason, string? keyId = null, string? replacementId = null)
    {
        if (operatorId <= 0)
            throw new BusinessException("需要有效的管理员身份。", 403, "IntegrationApiKey.OperatorRequired");

        return repository.AddAuditAsync(new IntegrationApiKeyAudit
        {
            Id = SnowFlakeSingle.Instance.NextId(),
            ApplicationId = applicationId,
            KeyId = keyId,
            ReplacementKeyId = replacementId,
            Action = action,
            OperatorId = operatorId,
            Reason = reason,
            OccurredAtUtc = timeProvider.GetUtcNow().UtcDateTime
        });
    }

    private static IntegrationApiKeyCredentialVo ToVo(
        IntegrationApiKeyCredential credential, IntegrationApiKeyPolicy? policy, bool eligible, DateTime now)
    {
        var state = credential switch
        {
            { RevokedAtUtc: not null } => "Revoked",
            _ when !IsUsable(credential, now) => "Expired",
            _ when !eligible || policy is not { IsEnabled: true } || policy.Revision != credential.PolicyRevision => "Disabled",
            { RetiresAtUtc: not null } => "Retiring",
            _ => "Active"
        };
        return new(credential.Id, credential.Revision, credential.CreatedAtUtc, credential.ExpiresAtUtc,
            credential.RetiresAtUtc, credential.RevokedAtUtc, state);
    }

    private static bool IsUsable(IntegrationApiKeyCredential key, DateTime now) =>
        key.RevokedAtUtc == null && key.ExpiresAtUtc > now && (key.RetiresAtUtc == null || key.RetiresAtUtc > now);

    private static void EnsureInstanceTenant(long tenantId, string applicationId)
    {
        if (tenantId != 0)
            throw new BusinessException("当前租户无法管理实例集成密钥。", 403, "IntegrationApiKey.TenantForbidden");
        if (string.IsNullOrWhiteSpace(applicationId) || applicationId.Length > 100)
            throw new BusinessException("应用标识无效。", 400, "IntegrationApiKey.InvalidApplication");
    }

    private static void RequireValidDays(int days)
    {
        if (days is < 1 or > 365)
            throw new BusinessException("请输入 1 至 365 天的有效期。", 400, "IntegrationApiKey.InvalidLifetime");
    }

    private static string RequireReason(string? reason)
    {
        var label = reason?.Trim();
        if (label is not { Length: >= 1 and <= 500 } || label.Contains("rdk_", StringComparison.OrdinalIgnoreCase))
            throw new BusinessException("请输入 1 至 500 字且不含密钥的操作原因。", 400, "IntegrationApiKey.InvalidReason");
        return label;
    }

    private static BusinessException Conflict() =>
        new("授权或密钥状态已变化，请刷新后重试。", 409, "IntegrationApiKey.Conflict");
}
