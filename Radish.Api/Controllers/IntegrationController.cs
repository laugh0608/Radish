using System.ComponentModel.DataAnnotations;
using Asp.Versioning;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Radish.Api.Filters;
using Radish.Common.LogTool;
using Radish.IService;
using Radish.Model;
using Radish.Model.ViewModels;

namespace Radish.Api.Controllers;

[ApiController]
[ApiVersion(1)]
[ApiErrorContract]
[Authorize(Policy = IntegrationApiKeyAccess.WikiCatalogPolicy)]
[SuppressAuditPayload]
[ResponseCache(Location = ResponseCacheLocation.None, NoStore = true)]
[Route("api/v{version:apiVersion}/[controller]/[action]")]
public sealed class IntegrationController(IWikiDocumentService wiki) : ControllerBase
{
    [HttpGet]
    public async Task<MessageModel<PageModel<IntegrationWikiCatalogItemVo>>> WikiCatalog(
        [Range(1, 10_000)] int pageIndex = 1, [Range(1, 100)] int pageSize = 20) =>
        MessageModel<PageModel<IntegrationWikiCatalogItemVo>>.Success("读取公开 Wiki 目录成功",
            await wiki.GetIntegrationPublicCatalogAsync(pageIndex, pageSize));
}
