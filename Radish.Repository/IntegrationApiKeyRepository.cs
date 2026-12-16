using Radish.IRepository;
using Radish.Model;
using Radish.Repository.Base;
using Radish.Repository.UnitOfWorks;
using SqlSugar;

namespace Radish.Repository;

public sealed class IntegrationApiKeyRepository(IUnitOfWorkManage unitOfWork)
    : BaseRepository<IntegrationApiKeyPolicy>(unitOfWork), IIntegrationApiKeyRepository
{
    public async Task<IntegrationApiKeyPolicy?> GetPolicyAsync(string applicationId) =>
        await DbProtectedClient.Queryable<IntegrationApiKeyPolicy>().InSingleAsync(applicationId);

    public async Task<bool> TryCreatePolicyAsync(IntegrationApiKeyPolicy policy)
    {
        var db = DbProtectedClient;
        var table = RepositorySqlHelper.GetTableIdentifier<IntegrationApiKeyPolicy>(db);
        var columns = new[]
        {
            nameof(IntegrationApiKeyPolicy.Id), nameof(IntegrationApiKeyPolicy.IsEnabled), nameof(IntegrationApiKeyPolicy.Revision),
            nameof(IntegrationApiKeyPolicy.WindowMinute), nameof(IntegrationApiKeyPolicy.UsedInWindow)
        }.Select(name => RepositorySqlHelper.GetColumnIdentifier<IntegrationApiKeyPolicy>(db, name)).ToArray();
        return await db.Ado.ExecuteCommandAsync($"""
            INSERT INTO {table} ({string.Join(", ", columns)}) VALUES (@id, @isEnabled, @revision, 0, 0)
            ON CONFLICT ({columns[0]}) DO NOTHING
            """,
            new SugarParameter("@id", policy.Id), new SugarParameter("@isEnabled", policy.IsEnabled),
            new SugarParameter("@revision", policy.Revision)) == 1;
    }

    public async Task<bool> UpdatePolicyAsync(IntegrationApiKeyPolicy policy, long expectedRevision) =>
        await DbProtectedClient.Updateable(policy)
            .UpdateColumns(item => new { item.IsEnabled, item.Revision })
            .Where(item => item.Id == policy.Id && item.Revision == expectedRevision).ExecuteCommandAsync() == 1;

    public async Task<bool> LockEnabledPolicyAsync(string applicationId, long revision) =>
        await DbProtectedClient.Updateable<IntegrationApiKeyPolicy>().SetColumns(item => item.Revision == revision)
            .Where(item => item.Id == applicationId && item.IsEnabled && item.Revision == revision).ExecuteCommandAsync() == 1;

    public async Task<IntegrationApiKeyCredential?> GetCredentialAsync(string keyId) =>
        await DbProtectedClient.Queryable<IntegrationApiKeyCredential>().InSingleAsync(keyId);

    public async Task<IReadOnlyList<IntegrationApiKeyCredential>> ListCredentialsAsync(string applicationId) =>
        await DbProtectedClient.Queryable<IntegrationApiKeyCredential>().Where(item => item.ApplicationId == applicationId)
            .OrderByDescending(item => item.CreatedAtUtc).OrderByDescending(item => item.Id).ToListAsync();

    public async Task AddCredentialAsync(IntegrationApiKeyCredential credential)
    {
        if (await DbProtectedClient.Insertable(credential).ExecuteCommandAsync() != 1)
            throw new InvalidOperationException("第三方 API Key 凭据写入失败。");
    }

    public async Task<bool> UpdateCredentialAsync(IntegrationApiKeyCredential credential, long expectedRevision) =>
        await DbProtectedClient.Updateable(credential)
            .UpdateColumns(item => new { item.RetiresAtUtc, item.RevokedAtUtc, item.Revision })
            .Where(item => item.Id == credential.Id && item.ApplicationId == credential.ApplicationId &&
                           item.Revision == expectedRevision).ExecuteCommandAsync() == 1;

    public async Task AddAuditAsync(IntegrationApiKeyAudit audit)
    {
        if (await DbProtectedClient.Insertable(audit).ExecuteCommandAsync() != 1)
            throw new InvalidOperationException("第三方 API Key 审计写入失败。");
    }

    public async Task<IReadOnlyList<IntegrationApiKeyAudit>> ListAuditAsync(string applicationId) =>
        await DbProtectedClient.Queryable<IntegrationApiKeyAudit>().Where(item => item.ApplicationId == applicationId)
            .OrderByDescending(item => item.Id).Take(50).ToListAsync();

    public async Task<bool> TryConsumeQuotaAsync(string applicationId, long revision, long minute, int limit) =>
        await DbProtectedClient.Updateable<IntegrationApiKeyPolicy>()
            .SetColumns(item => new IntegrationApiKeyPolicy
            {
                WindowMinute = minute,
                UsedInWindow = SqlFunc.IIF(item.WindowMinute == minute, item.UsedInWindow + 1, 1)
            })
            .Where(item => item.Id == applicationId && item.IsEnabled && item.Revision == revision &&
                (item.WindowMinute < minute || item.WindowMinute == minute && item.UsedInWindow < limit))
            .ExecuteCommandAsync() == 1;
}
