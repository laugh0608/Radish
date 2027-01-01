using Asp.Versioning;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Radish.Api.Filters;
using Radish.Common.HttpContextTool;
using Radish.IService;
using Radish.Model;
using Radish.Model.DtoModels;
using Radish.Model.ViewModels;

namespace Radish.Api.Controllers;

[ApiController]
[ApiVersion(1)]
[Route("api/v{version:apiVersion}/[controller]/[action]")]
[Produces("application/json")]
[ApiErrorContract]
[Authorize(Policy = AuthorizationPolicies.Client)]
[ResponseCache(NoStore = true, Location = ResponseCacheLocation.None)]
public sealed class FarmController(IFarmService farm, ICurrentUserAccessor currentUser) : ControllerBase
{
    [HttpGet]
    public async Task<MessageModel<FarmVo>> GetMine() => MessageModel<FarmVo>.Success(
        "查询成功", await farm.GetMineAsync(currentUser.Current.TenantId, currentUser.Current.UserId));

    [HttpPost]
    public Task<MessageModel<FarmMutationVo>> ClaimSeed(FarmMutationDto request) => Apply(FarmActionKind.ClaimSeed, request);

    [HttpPost]
    public Task<MessageModel<FarmMutationVo>> Plant(FarmMutationDto request) => Apply(FarmActionKind.Plant, request);

    [HttpPost]
    public Task<MessageModel<FarmMutationVo>> Harvest(FarmMutationDto request) => Apply(FarmActionKind.Harvest, request);

    private async Task<MessageModel<FarmMutationVo>> Apply(FarmActionKind kind, FarmMutationDto request) =>
        MessageModel<FarmMutationVo>.Success(
            "操作成功", await farm.ApplyAsync(currentUser.Current.TenantId, currentUser.Current.UserId, kind, request));
}
