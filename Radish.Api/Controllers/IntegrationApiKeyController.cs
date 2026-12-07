using Asp.Versioning;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Radish.Api.Filters;
using Radish.Common.HttpContextTool;
using Radish.Common.LogTool;
using Radish.Common.PermissionTool;
using Radish.IService;
using Radish.Model;
using Radish.Model.DtoModels;
using Radish.Model.ViewModels;

namespace Radish.Api.Controllers;

[ApiController]
[ApiVersion(1)]
[ApiErrorContract]
[Authorize(Policy = AuthorizationPolicies.Client)]
[RequireConsolePermission(ConsolePermissions.ApplicationsView)]
[RequireIntegrationApiKeyTransport]
[SuppressAuditPayload]
[ResponseCache(Location = ResponseCacheLocation.None, NoStore = true)]
[Route("api/v{version:apiVersion}/[controller]/[action]")]
public sealed class IntegrationApiKeyController(IIntegrationApiKeyService keys, ICurrentUserAccessor current) : ControllerBase
{
    [HttpGet("{applicationId}")]
    [RequireConsolePermission(ConsolePermissions.IntegrationApiKeysView)]
    public async Task<MessageModel<IntegrationApiKeyPolicyVo>> GetPolicy(string applicationId) =>
        MessageModel<IntegrationApiKeyPolicyVo>.Success("获取应用密钥授权成功",
            await keys.GetPolicyAsync(current.Current.TenantId, applicationId));

    [HttpPut("{applicationId}")]
    [RequireConsolePermission(ConsolePermissions.IntegrationApiKeysManagePolicy)]
    public async Task<MessageModel<string>> SetPolicy(string applicationId, SetIntegrationApiKeyPolicyDto request)
    {
        await keys.SetPolicyAsync(current.Current.TenantId, current.Current.UserId, applicationId, request);
        return MessageModel<string>.Success("应用密钥授权已更新");
    }

    [HttpPost("{applicationId}")]
    [RequireConsolePermission(ConsolePermissions.IntegrationApiKeysIssue)]
    public async Task<MessageModel<IntegrationApiKeyIssuedVo>> Issue(string applicationId, IssueIntegrationApiKeyDto request) =>
        MessageModel<IntegrationApiKeyIssuedVo>.Success("签发成功",
            await keys.IssueAsync(current.Current.TenantId, current.Current.UserId, applicationId, request));

    [HttpPost("{applicationId}/{keyId}")]
    [RequireConsolePermission(ConsolePermissions.IntegrationApiKeysIssue)]
    public async Task<MessageModel<IntegrationApiKeyIssuedVo>> Rotate(
        string applicationId, string keyId, RotateIntegrationApiKeyDto request) =>
        MessageModel<IntegrationApiKeyIssuedVo>.Success("轮换成功",
            await keys.RotateAsync(current.Current.TenantId, current.Current.UserId, applicationId, keyId, request));

    [HttpPost("{applicationId}/{keyId}")]
    [RequireConsolePermission(ConsolePermissions.IntegrationApiKeysRevoke)]
    public async Task<MessageModel<string>> Revoke(string applicationId, string keyId, RevokeIntegrationApiKeyDto request)
    {
        await keys.RevokeAsync(current.Current.TenantId, current.Current.UserId, applicationId, keyId, request);
        return MessageModel<string>.Success("密钥已撤销");
    }
}
