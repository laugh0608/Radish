using Asp.Versioning;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Radish.Api.Filters;
using Radish.Common.HttpContextTool;
using Radish.Common.PermissionTool;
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
public sealed class CommunityBadgeController(
    ICommunityBadgeService badges, ICurrentUserAccessor currentUser) : ControllerBase
{
    private CurrentUser Current => currentUser.Current;

    [HttpGet]
    public async Task<MessageModel<IReadOnlyList<CommunityBadgeVo>>> GetMine() =>
        MessageModel<IReadOnlyList<CommunityBadgeVo>>.Success(
            "获取徽章成功", await badges.GetMineAsync(Current.TenantId, Current.UserId));

    [HttpPut]
    public async Task<MessageModel<CommunityBadgeVo>> SetVisibility(SetCommunityBadgeVisibilityDto request) =>
        MessageModel<CommunityBadgeVo>.Success(
            "徽章展示已更新", await badges.SetVisibilityAsync(Current.TenantId, Current.UserId, request));

    [HttpGet]
    [RequireConsolePermission(ConsolePermissions.UsersView)]
    [RequireConsolePermission(ConsolePermissions.CommunityBadgesView)]
    public async Task<MessageModel<CommunityBadgeAdminVo>> AdminGetUser(
        long userId, string badgeKey = CommunityBadgeKeys.FirstPublicTopic) =>
        MessageModel<CommunityBadgeAdminVo>.Success(
            "获取徽章历史成功", await badges.GetAdminUserAsync(Current.TenantId, userId, badgeKey));

    [HttpPost]
    [RequireConsolePermission(ConsolePermissions.UsersView)]
    [RequireConsolePermission(ConsolePermissions.CommunityBadgesView)]
    [RequireConsolePermission(ConsolePermissions.CommunityBadgesGrant)]
    public async Task<MessageModel<CommunityBadgeVo>> AdminChangeGrant(ChangeCommunityBadgeGrantDto request) =>
        MessageModel<CommunityBadgeVo>.Success(
            "徽章状态已更新", await badges.ChangeGrantAsync(Current.TenantId, Current.UserId, request));

    [HttpGet]
    [RequireConsolePermission(ConsolePermissions.UsersView)]
    [RequireConsolePermission(ConsolePermissions.CommunityBadgesRules)]
    public async Task<MessageModel<CommunityBadgeRuleVo>> AdminGetRule(string badgeKey = CommunityBadgeKeys.FirstPublicTopic) =>
        MessageModel<CommunityBadgeRuleVo>.Success("获取规则成功", await badges.GetRuleAsync(Current.TenantId, badgeKey));

    [HttpPut]
    [RequireConsolePermission(ConsolePermissions.UsersView)]
    [RequireConsolePermission(ConsolePermissions.CommunityBadgesRules)]
    public async Task<MessageModel<CommunityBadgeRuleVo>> AdminSetRule(SetCommunityBadgeRuleDto request) =>
        MessageModel<CommunityBadgeRuleVo>.Success(
            "徽章规则已更新", await badges.SetRuleAsync(Current.TenantId, Current.UserId, request));
}
