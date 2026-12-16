using System.Data;
using Radish.Common;
using Radish.Common.PermissionTool;
using Radish.Model;
using SqlSugar;

namespace Radish.DbMigrate;

internal static partial class InitialDataSeeder
{
    private sealed record ConsoleResourceSeed(
        long Id,
        long ParentId,
        string ResourceKey,
        string ResourceName,
        string ResourceType,
        string ModuleKey,
        string? RoutePath,
        int OrderSort,
        bool ShowInSidebar,
        bool ShowInSearch,
        string? Description = null,
        string? Icon = null);

    private sealed record ConsoleResourceApiSeed(long ResourceId, string LinkUrl, string RelationType);

    private static readonly ConsoleResourceSeed[] ConsoleResourceSeeds =
    [
        new(60990, 0, ConsolePermissions.Access, "Console 访问", "Entry", "console-access", null, 1, false, false, "控制 WebOS Console 入口与 Console SPA 访问"),
        new(61000, 0, ConsolePermissions.DashboardView, "仪表盘", "Page", "dashboard", "/", 10, true, true, "Dashboard 页面"),
        new(61010, 0, ConsolePermissions.ApplicationsView, "应用管理", "Page", "applications", "/applications", 20, true, true, "应用管理页面"),
        new(61011, 61010, ConsolePermissions.ApplicationsCreate, "新增应用", "Button", "applications", null, 21, false, false),
        new(61012, 61010, ConsolePermissions.ApplicationsEdit, "编辑应用", "Button", "applications", null, 22, false, false),
        new(61013, 61010, ConsolePermissions.ApplicationsDelete, "删除应用", "Button", "applications", null, 23, false, false),
        new(61014, 61010, ConsolePermissions.ApplicationsResetSecret, "重置密钥", "Button", "applications", null, 24, false, false),
        new(61015, 61010, ConsolePermissions.IntegrationApiKeysView, "查看应用 API Key", "Button", "applications", null, 25, false, false),
        new(61016, 61010, ConsolePermissions.IntegrationApiKeysManagePolicy, "管理 API Key 授权", "Button", "applications", null, 26, false, false),
        new(61017, 61010, ConsolePermissions.IntegrationApiKeysIssue, "签发与轮换 API Key", "Button", "applications", null, 27, false, false),
        new(61018, 61010, ConsolePermissions.IntegrationApiKeysRevoke, "撤销 API Key", "Button", "applications", null, 28, false, false),
        new(61020, 0, ConsolePermissions.ProductsView, "商品管理", "Page", "products", "/products", 30, true, true, "商品管理页面"),
        new(61021, 61020, ConsolePermissions.ProductsCreate, "新增商品", "Button", "products", null, 31, false, false),
        new(61022, 61020, ConsolePermissions.ProductsEdit, "编辑商品", "Button", "products", null, 32, false, false),
        new(61023, 61020, ConsolePermissions.ProductsDelete, "删除商品", "Button", "products", null, 33, false, false),
        new(61024, 61020, ConsolePermissions.ProductsToggleSale, "上下架商品", "Button", "products", null, 34, false, false),
        new(61030, 0, ConsolePermissions.OrdersView, "订单管理", "Page", "orders", "/orders", 40, true, true, "订单管理页面"),
        new(61031, 61030, ConsolePermissions.OrdersRetry, "重试发放", "Button", "orders", null, 41, false, false),
        new(61032, 61030, ConsolePermissions.OrdersRemark, "备注订单", "Button", "orders", null, 42, false, false),
        new(61040, 0, ConsolePermissions.UsersView, "用户管理", "Page", "users", "/users", 50, true, true, "用户管理页面"),
        new(61043, 61040, ConsolePermissions.UsersDisable, "停用账号", "Button", "users", null, 53, false, false),
        new(61047, 61040, ConsolePermissions.CommunityBadgesView, "查看社区徽章", "Button", "users", null, 54, false, false),
        new(61048, 61040, ConsolePermissions.CommunityBadgesGrant, "授予或撤销社区徽章", "Button", "users", null, 55, false, false),
        new(61049, 61040, ConsolePermissions.CommunityBadgesRules, "管理社区徽章规则", "Button", "users", null, 56, false, false),
        new(61041, 61040, ConsolePermissions.BenefitsView, "查看用户权益", "Button", "users", null, 51, false, false),
        new(61042, 61040, ConsolePermissions.BenefitsRevoke, "撤销用户权益", "Button", "users", null, 52, false, false),
        new(61150, 0, ConsolePermissions.ChannelDiscoverabilityView, "频道公开摘要", "Page", "channel-discoverability", "/channel-discoverability", 53, true, true, "显式管理频道是否进入匿名社区发现摘要"),
        new(61151, 61150, ConsolePermissions.ChannelDiscoverabilityManage, "修改频道公开摘要", "Button", "channel-discoverability", null, 54, false, false, "开启或关闭频道匿名公开摘要资格"),
        new(61050, 0, ConsolePermissions.RolesView, "角色管理", "Page", "roles", "/roles", 60, true, true, "角色管理页面"),
        new(61051, 61050, ConsolePermissions.RolesCreate, "新增角色", "Button", "roles", null, 61, false, false),
        new(61052, 61050, ConsolePermissions.RolesEdit, "编辑角色", "Button", "roles", null, 62, false, false),
        new(61053, 61050, ConsolePermissions.RolesToggle, "启停角色", "Button", "roles", null, 63, false, false),
        new(61054, 61050, ConsolePermissions.RolesDelete, "删除角色", "Button", "roles", null, 64, false, false),
        new(61100, 0, ConsolePermissions.CategoriesView, "分类管理", "Page", "categories", "/categories", 65, true, true, "论坛分类管理页面"),
        new(61101, 61100, ConsolePermissions.CategoriesCreate, "新增分类", "Button", "categories", null, 66, false, false),
        new(61102, 61100, ConsolePermissions.CategoriesEdit, "编辑分类", "Button", "categories", null, 67, false, false),
        new(61103, 61100, ConsolePermissions.CategoriesDelete, "删除分类", "Button", "categories", null, 68, false, false),
        new(61104, 61100, ConsolePermissions.CategoriesRestore, "恢复分类", "Button", "categories", null, 69, false, false),
        new(61105, 61100, ConsolePermissions.CategoriesToggle, "启停分类", "Button", "categories", null, 70, false, false),
        new(61106, 61100, ConsolePermissions.CategoriesSort, "分类排序", "Button", "categories", null, 71, false, false),
        new(61060, 0, ConsolePermissions.TagsView, "标签管理", "Page", "tags", "/tags", 70, true, true, "标签管理页面"),
        new(61061, 61060, ConsolePermissions.TagsCreate, "新增标签", "Button", "tags", null, 71, false, false),
        new(61062, 61060, ConsolePermissions.TagsEdit, "编辑标签", "Button", "tags", null, 72, false, false),
        new(61063, 61060, ConsolePermissions.TagsDelete, "删除标签", "Button", "tags", null, 73, false, false),
        new(61064, 61060, ConsolePermissions.TagsRestore, "恢复标签", "Button", "tags", null, 74, false, false),
        new(61065, 61060, ConsolePermissions.TagsToggle, "启停标签", "Button", "tags", null, 75, false, false),
        new(61066, 61060, ConsolePermissions.TagsSort, "标签排序", "Button", "tags", null, 76, false, false),
        new(61140, 0, ConsolePermissions.DocsView, "文档治理", "Page", "documents", "/documents", 83, true, true, "文档状态、权限、版本与导入导出治理页面"),
        new(61141, 61140, ConsolePermissions.DocsPublish, "发布与下架文档", "Button", "documents", null, 831, false, false),
        new(61149, 61140, ConsolePermissions.DocsReview, "审核作者草稿", "Button", "documents", null, 839, false, false),
        new(61142, 61140, ConsolePermissions.DocsArchive, "归档文档", "Button", "documents", null, 832, false, false),
        new(61143, 61140, ConsolePermissions.DocsDelete, "删除文档", "Button", "documents", null, 833, false, false),
        new(61144, 61140, ConsolePermissions.DocsRestore, "恢复文档", "Button", "documents", null, 834, false, false),
        new(61145, 61140, ConsolePermissions.DocsPermissions, "文档权限策略", "Button", "documents", null, 835, false, false),
        new(61146, 61140, ConsolePermissions.DocsRollback, "回滚文档版本", "Button", "documents", null, 836, false, false),
        new(61147, 61140, ConsolePermissions.DocsImport, "导入 Markdown", "Button", "documents", null, 837, false, false),
        new(61148, 61140, ConsolePermissions.DocsExport, "导出 Markdown", "Button", "documents", null, 838, false, false),
        new(61070, 0, ConsolePermissions.StickersView, "表情包管理", "Page", "stickers", "/stickers", 80, true, true, "表情包管理页面"),
        new(61071, 61070, ConsolePermissions.StickersCreate, "新增表情包", "Button", "stickers", null, 81, false, false),
        new(61072, 61070, ConsolePermissions.StickersEdit, "编辑表情包", "Button", "stickers", null, 82, false, false),
        new(61073, 61070, ConsolePermissions.StickersDelete, "删除表情包", "Button", "stickers", null, 83, false, false),
        new(61074, 61070, ConsolePermissions.StickersToggle, "启停表情包", "Button", "stickers", null, 84, false, false),
        new(61075, 61070, ConsolePermissions.StickersSort, "表情包排序", "Button", "stickers", null, 85, false, false),
        new(61076, 61070, ConsolePermissions.StickersBatchUpload, "批量上传表情包", "Button", "stickers", null, 86, false, false),
        new(61110, 0, ConsolePermissions.ModerationView, "内容治理", "Page", "moderation", "/moderation", 82, true, true, "举报审核与治理动作页面"),
        new(61111, 61110, ConsolePermissions.ModerationReview, "审核治理", "Button", "moderation", null, 83, false, false),
        new(61112, 61110, ConsolePermissions.ModerationAction, "执行治理动作", "Button", "moderation", null, 84, false, false),
        new(61113, 61110, ConsolePermissions.ModerationAppeal, "审核治理申诉", "Button", "moderation", null, 85, false, false),
        new(61120, 0, ConsolePermissions.CoinsView, "胡萝卜管理", "Page", "coins", "/coins", 84, true, true, "用户胡萝卜查询与调账页面"),
        new(61121, 61120, ConsolePermissions.CoinsAdjust, "调整胡萝卜", "Button", "coins", null, 85, false, false),
        new(61130, 0, ConsolePermissions.ExperienceView, "经验等级", "Page", "experience", "/experience", 86, true, true, "用户经验与等级配置页面"),
        new(61131, 61130, ConsolePermissions.ExperienceAdjust, "调整经验", "Button", "experience", null, 87, false, false),
        new(61132, 61130, ConsolePermissions.ExperienceRecalculate, "重算等级配置", "Button", "experience", null, 88, false, false),
        new(61133, 61130, ConsolePermissions.ExperienceFreeze, "冻结与解冻经验", "Button", "experience", null, 89, false, false),
        new(61080, 0, ConsolePermissions.SystemConfigView, "系统配置", "Page", "system-config", "/system-config", 90, true, true, "系统配置页面"),
        new(61081, 61080, ConsolePermissions.SystemConfigCreate, "新增配置", "Button", "system-config", null, 91, false, false),
        new(61082, 61080, ConsolePermissions.SystemConfigEdit, "编辑配置", "Button", "system-config", null, 92, false, false),
        new(61083, 61080, ConsolePermissions.SystemConfigDelete, "删除配置", "Button", "system-config", null, 93, false, false),
        new(61090, 0, ConsolePermissions.HangfireView, "定时任务", "Entry", "hangfire", "/hangfire", 100, true, true, "Hangfire Dashboard"),
        new(61091, 61090, ConsolePermissions.HangfireReplay, "重放可靠任务", "Button", "hangfire", null, 101, false, false),
        new(61170, 0, ConsolePermissions.LogsView, "运行日志", "Page", "system-logs", "/system/logs", 110, true, true),
        new(61171, 61170, ConsolePermissions.LogsExport, "导出运行日志", "Button", "system-logs", null, 111, false, false),
        new(61172, 61170, ConsolePermissions.LogsAudit, "查看审计摘要", "Button", "system-logs", null, 112, false, false),
        new(61173, 0, ConsolePermissions.AlertsView, "运维告警", "Page", "system-alerts", "/system/alerts", 120, true, true),
        new(61174, 61173, ConsolePermissions.AlertsManage, "处理运维告警", "Button", "system-alerts", null, 121, false, false)
    ];

    private static readonly ConsoleResourceApiSeed[] ConsoleResourceApiSeeds =
    [
        new(61000, "/api/v1/Statistics/GetDashboardStats", "View"),
        new(61000, "/api/v1/Statistics/GetOrderTrend", "View"),
        new(61000, "/api/v1/Statistics/GetProductSalesRanking", "View"),
        new(61000, "/api/v1/Statistics/GetUserLevelDistribution", "View"),
        new(61010, "/api/v1/Client/GetClients", "View"),
        new(61010, "/api/v1/Client/GetClient/.+", "View"),
        new(61011, "/api/v1/Client/CreateClient", "Action"),
        new(61012, "/api/v1/Client/GetClient/.+", "View"),
        new(61012, "/api/v1/Client/UpdateClient/.+", "Action"),
        new(61013, "/api/v1/Client/DeleteClient/.+", "Action"),
        new(61014, "/api/v1/Client/ResetClientSecret/.+", "Action"),
        new(61015, "/api/v1/IntegrationApiKey/GetPolicy/.+", "View"),
        new(61016, "/api/v1/IntegrationApiKey/SetPolicy/.+", "Action"),
        new(61017, "/api/v1/IntegrationApiKey/Issue/.+", "Action"),
        new(61017, "/api/v1/IntegrationApiKey/Rotate/.+/.+", "Action"),
        new(61018, "/api/v1/IntegrationApiKey/Revoke/.+/.+", "Action"),
        new(61020, "/api/v1/Shop/GetCategories", "View"),
        new(61020, "/api/v1/Shop/AdminGetProducts", "View"),
        new(61020, "/api/v1/Shop/AdminGetProduct/\\d+", "View"),
        new(61021, "/api/v1/Shop/CreateProduct", "Action"),
        new(61022, "/api/v1/Shop/UpdateProduct", "Action"),
        new(61023, "/api/v1/Shop/DeleteProduct/.+", "Action"),
        new(61024, "/api/v1/Shop/PutOnSale/.+", "Action"),
        new(61024, "/api/v1/Shop/TakeOffSale/.+", "Action"),
        new(61030, "/api/v1/Shop/AdminGetOrders", "View"),
        new(61030, "/api/v1/Shop/AdminGetOrder/.+", "View"),
        new(61041, "/api/v1/Shop/AdminGetEntitlementOperations", "View"),
        new(61041, "/api/v1/Shop/AdminGetUserBenefits", "View"),
        new(61042, "/api/v1/Shop/AdminRevokeBenefit/.+", "Action"),
        new(61031, "/api/v1/Shop/RetryGrantBenefit/.+", "Action"),
        new(61032, "/api/v1/Shop/AdminRemarkOrder/.+", "Action"),
        new(61043, "/api/v1/User/DisableAccount/\\d+", "Action"),
        new(61040, "/api/v1/User/GetUserList", "View"),
        new(61047, "/api/v1/CommunityBadge/AdminGetUser", "View"),
        new(61048, "/api/v1/CommunityBadge/AdminChangeGrant", "Action"),
        new(61049, "/api/v1/CommunityBadge/AdminGetRule", "View"),
        new(61049, "/api/v1/CommunityBadge/AdminSetRule", "Action"),
        new(61040, "/api/v1/User/GetUserById/\\d+", "View"),
        new(61150, "/api/v1/ChannelDiscoverability/GetPage", "View"),
        new(61150, "/api/v1/ChannelDiscoverability/GetById", "View"),
        new(61150, "/api/v1/ChannelDiscoverability/GetHistory", "View"),
        new(61151, "/api/v1/ChannelDiscoverability/UpdateVisibility/.+", "Action"),
        new(61050, "/api/v1/Role/GetRoleList", "View"),
        new(61050, "/api/v1/Role/GetRoleById", "View"),
        new(61050, "/api/v1/ConsoleAuthorization/GetResourceTree", "View"),
        new(61050, "/api/v1/ConsoleAuthorization/GetRoleAuthorization", "View"),
        new(61050, "/api/v1/ConsoleAuthorization/GetRolePermissionPreview", "View"),
        new(61051, "/api/v1/Role/CreateRole", "Action"),
        new(61052, "/api/v1/Role/GetRoleById", "View"),
        new(61052, "/api/v1/Role/UpdateRole", "Action"),
        new(61052, "/api/v1/ConsoleAuthorization/SaveRoleAuthorization", "Action"),
        new(61053, "/api/v1/Role/ToggleRoleStatus", "Action"),
        new(61054, "/api/v1/Role/DeleteRole", "Action"),
        new(61100, "/api/v1/Category/GetPage", "View"),
        new(61101, "/api/v1/Category/Create", "Action"),
        new(61102, "/api/v1/Category/Update/.+", "Action"),
        new(61103, "/api/v1/Category/Delete/.+", "Action"),
        new(61104, "/api/v1/Category/Restore/.+", "Action"),
        new(61105, "/api/v1/Category/ToggleStatus/.+", "Action"),
        new(61106, "/api/v1/Category/UpdateSort/.+", "Action"),
        new(61060, "/api/v1/Tag/GetPage", "View"),
        new(61061, "/api/v1/Tag/Create", "Action"),
        new(61062, "/api/v1/Tag/Update/.+", "Action"),
        new(61063, "/api/v1/Tag/Delete/.+", "Action"),
        new(61064, "/api/v1/Tag/Restore/.+", "Action"),
        new(61065, "/api/v1/Tag/ToggleStatus/.+", "Action"),
        new(61066, "/api/v1/Tag/UpdateSort/.+", "Action"),
        new(61140, "/api/v1/Wiki/AdminGetList", "View"),
        new(61140, "/api/v1/Wiki/AdminGetTree", "View"),
        new(61140, "/api/v1/Wiki/AdminGetById/\\d+", "View"),
        new(61140, "/api/v1/Wiki/AdminGetGovernanceHistory/\\d+", "View"),
        new(61149, "/api/v1/Wiki/AdminGetReviewQueue", "View"),
        new(61149, "/api/v1/Wiki/AdminGetDraftById/\\d+", "View"),
        new(61149, "/api/v1/Wiki/AdminReviewDraft/\\d+", "Action"),
        new(61140, "/api/v1/Wiki/GetRevisionList/\\d+", "View"),
        new(61140, "/api/v1/Wiki/GetRevisionDetail/\\d+", "View"),
        new(61141, "/api/v1/Wiki/Publish/\\d+", "Action"),
        new(61141, "/api/v1/Wiki/Unpublish/\\d+", "Action"),
        new(61142, "/api/v1/Wiki/Archive/\\d+", "Action"),
        new(61143, "/api/v1/Wiki/Delete/\\d+", "Action"),
        new(61144, "/api/v1/Wiki/Restore/\\d+", "Action"),
        new(61145, "/api/v1/Wiki/UpdateAccessPolicy/\\d+", "Action"),
        new(61146, "/api/v1/Wiki/Rollback/\\d+", "Action"),
        new(61147, "/api/v1/Wiki/ImportMarkdown", "Action"),
        new(61148, "/api/v1/Wiki/ExportMarkdown/\\d+", "Action"),
        new(61070, "/api/v1/Sticker/GetAdminGroups", "View"),
        new(61070, "/api/v1/Sticker/GetGroupStickers/.+", "View"),
        new(61071, "/api/v1/Sticker/CreateGroup", "Action"),
        new(61071, "/api/v1/Sticker/AddSticker", "Action"),
        new(61072, "/api/v1/Sticker/UpdateGroup/.+", "Action"),
        new(61072, "/api/v1/Sticker/UpdateSticker/.+", "Action"),
        new(61073, "/api/v1/Sticker/DeleteGroup/.+", "Action"),
        new(61073, "/api/v1/Sticker/DeleteSticker/.+", "Action"),
        new(61074, "/api/v1/Sticker/UpdateGroupStatus/.+", "Action"),
        new(61075, "/api/v1/Sticker/BatchUpdateSort", "Action"),
        new(61076, "/api/v1/Sticker/BatchAddStickers", "Action"),
        new(61076, "/api/v1/Sticker/NormalizeCode", "Action"),
        new(61071, "/api/v1/Sticker/CheckGroupCode", "Action"),
        new(61072, "/api/v1/Sticker/CheckGroupCode", "Action"),
        new(61071, "/api/v1/Sticker/CheckStickerCode", "Action"),
        new(61072, "/api/v1/Sticker/CheckStickerCode", "Action"),
        new(61110, "/api/v1/ContentModeration/GetCaseQueue", "View"),
        new(61110, "/api/v1/ContentModeration/GetCase/.+", "View"),
        new(61110, "/api/v1/ContentModeration/GetCaseEvents", "View"),
        new(61110, "/api/v1/ContentModeration/GetAppealQueue", "View"),
        new(61111, "/api/v1/ContentModeration/CaptureEvidence", "Action"),
        new(61111, "/api/v1/ContentModeration/ReviewCase", "Action"),
        new(61113, "/api/v1/ContentModeration/GetAppeal/.+", "View"),
        new(61113, "/api/v1/ContentModeration/GetAppealEvents", "View"),
        new(61113, "/api/v1/ContentModeration/StartAppealReview", "Action"),
        new(61113, "/api/v1/ContentModeration/CaptureAppealEvidence", "Action"),
        new(61113, "/api/v1/ContentModeration/ReviewAppeal", "Action"),
        new(61112, "/api/v1/ContentModeration/ReviewCase", "Action"),
        new(61112, "/api/v1/ContentModeration/ApplyCorrectiveAction", "Action"),
        new(61112, "/api/v1/ContentModeration/ExecuteAppealRelief", "Action"),
        new(61120, "/api/v1/Coin/GetBalanceByUserId", "View"),
        new(61120, "/api/v1/Coin/AdminGetTransactions", "View"),
        new(61121, "/api/v1/Coin/AdminAdjustBalance", "Action"),
        new(61130, "/api/v1/Experience/GetUserExperience/.+", "View"),
        new(61130, "/api/v1/Experience/GetUserDailyStats/.+", "View"),
        new(61130, "/api/v1/Experience/GetLevelConfigs", "View"),
        new(61130, "/api/v1/Experience/GetUserGovernanceActions/.+", "View"),
        new(61130, "/api/v1/Experience/GetUserTransactions/.+", "View"),
        new(61131, "/api/v1/Experience/AdminAdjustExperience", "Action"),
        new(61133, "/api/v1/Experience/AdminFreezeExperience", "Action"),
        new(61133, "/api/v1/Experience/AdminUnfreezeExperience", "Action"),
        new(61133, "/api/v1/Experience/AdminRecordGovernanceReview", "Action"),
        new(61132, "/api/v1/Experience/RecalculateLevelConfigs", "Action"),
        new(61080, "/api/v1/SystemConfig/GetSystemConfigs", "View"),
        new(61080, "/api/v1/SystemConfig/GetConfigCategories", "View"),
        new(61080, "/api/v1/SystemConfig/GetConfigById", "View"),
        new(61081, "/api/v1/SystemConfig/CreateConfig", "Action"),
        new(61082, "/api/v1/SystemConfig/GetConfigById", "View"),
        new(61082, "/api/v1/SystemConfig/UpdateConfig", "Action"),
        new(61082, "/api/v1/SystemConfig/RestoreConfigDefault", "Action"),
        new(61083, "/api/v1/SystemConfig/DeleteConfig", "Action"),
        new(61090, "/hangfire(/.*)?", "View"),
        new(61090, "/api/v1/HangfireSession/Create", "View"),
        new(61090, "/api/v1/ReliableOutbox/GetDeadLetters", "View"),
        new(61091, "/api/v1/ReliableOutbox/Replay", "Action"),
        new(61170, "/api/v1/RuntimeLogConsole/Query", "View"),
        new(61170, "/api/v1/RuntimeLogConsole/Detail", "View"),
        new(61170, "/api/v1/RuntimeLogConsole/History", "View"),
        new(61170, "/api/v1/RuntimeLogConsole/Pipeline", "View"),
        new(61171, "/api/v1/RuntimeLogConsole/Export", "Action"),
        new(61172, "/api/v1/RuntimeLogConsole/Audit", "View"),
        new(61173, "/api/v1/RuntimeLogConsole/Alerts", "View"),
        new(61173, "/api/v1/RuntimeLogConsole/Pipeline", "View"),
        new(61174, "/api/v1/RuntimeLogConsole/Transition", "Action")
    ];

    private static async Task SeedConsoleAuthorizationAsync(ISqlSugarClient db)
    {
        await EnsureConsoleAuthorizationTablesAsync(db);
        db.CodeFirst.InitTables<ConsoleResource, RoleConsoleResource, ConsoleResourceApiModule>();

        foreach (var spec in ConsoleResourceSeeds)
        {
            var existing = await db.Queryable<ConsoleResource>()
                .FirstAsync(item => item.ResourceKey == spec.ResourceKey);

            if (existing == null)
            {
                await db.Insertable(new ConsoleResource
                {
                    Id = spec.Id,
                    ParentId = spec.ParentId,
                    ResourceKey = spec.ResourceKey,
                    ResourceName = spec.ResourceName,
                    ResourceType = spec.ResourceType,
                    ModuleKey = spec.ModuleKey,
                    RoutePath = spec.RoutePath,
                    Icon = spec.Icon,
                    OrderSort = spec.OrderSort,
                    ShowInSidebar = spec.ShowInSidebar,
                    ShowInSearch = spec.ShowInSearch,
                    Description = spec.Description,
                    IsEnabled = true,
                    IsDeleted = false,
                    DeletedAt = null,
                    DeletedBy = null,
                    CreateBy = "System",
                    CreateId = 0,
                    ModifyBy = "System",
                    ModifyId = 0,
                    ModifyTime = DateTime.UtcNow
                }).ExecuteCommandAsync();
                continue;
            }

            await db.Updateable<ConsoleResource>()
                .SetColumns(item => new ConsoleResource
                {
                    ParentId = spec.ParentId,
                    ResourceName = spec.ResourceName,
                    ResourceType = spec.ResourceType,
                    ModuleKey = spec.ModuleKey,
                    RoutePath = spec.RoutePath,
                    Icon = spec.Icon,
                    OrderSort = spec.OrderSort,
                    ShowInSidebar = spec.ShowInSidebar,
                    ShowInSearch = spec.ShowInSearch,
                    Description = spec.Description,
                    IsEnabled = true,
                    IsDeleted = false,
                    DeletedAt = null,
                    DeletedBy = null,
                    ModifyBy = "System",
                    ModifyId = 0,
                    ModifyTime = DateTime.UtcNow
                })
                .Where(item => item.Id == existing.Id)
                .ExecuteCommandAsync();
        }

        var resourceMap = (await db.Queryable<ConsoleResource>()
                .Where(item => !item.IsDeleted)
                .ToListAsync())
            .ToDictionary(item => item.ResourceKey, item => item);

        var apiModuleMap = (await db.Queryable<ApiModule>()
                .Where(item => !item.IsDeleted && item.IsEnabled)
                .ToListAsync())
            .ToDictionary(item => item.LinkUrl, item => item, StringComparer.OrdinalIgnoreCase);

        foreach (var spec in ConsoleResourceApiSeeds)
        {
            var resource = ConsoleResourceSeeds.FirstOrDefault(item => item.Id == spec.ResourceId);
            if (resource == null || !resourceMap.TryGetValue(resource.ResourceKey, out var persistedResource))
            {
                continue;
            }

            if (!apiModuleMap.TryGetValue(spec.LinkUrl, out var apiModule))
            {
                WriteSeedEvent("dbmigrate.seed.permission_missing", warning: true);
                continue;
            }

            var existing = await db.Queryable<ConsoleResourceApiModule>()
                .FirstAsync(item => item.ConsoleResourceId == persistedResource.Id && item.ApiModuleId == apiModule.Id);

            if (existing == null)
            {
                await db.Insertable(new ConsoleResourceApiModule
                {
                    Id = BuildConsoleResourceApiModuleSeedId(spec.ResourceId, apiModule.Id),
                    ConsoleResourceId = persistedResource.Id,
                    ApiModuleId = apiModule.Id,
                    RelationType = spec.RelationType,
                    IsDeleted = false,
                    DeletedAt = null,
                    DeletedBy = null,
                    CreateBy = "System",
                    CreateId = 0,
                    ModifyBy = "System",
                    ModifyId = 0,
                    ModifyTime = DateTime.UtcNow
                }).ExecuteCommandAsync();
                continue;
            }

            await db.Updateable<ConsoleResourceApiModule>()
                .SetColumns(item => new ConsoleResourceApiModule
                {
                    RelationType = spec.RelationType,
                    IsDeleted = false,
                    DeletedAt = null,
                    DeletedBy = null,
                    ModifyBy = "System",
                    ModifyId = 0,
                    ModifyTime = DateTime.UtcNow
                })
                .Where(item => item.Id == existing.Id)
                .ExecuteCommandAsync();
        }

        if (resourceMap.TryGetValue(ConsolePermissions.ModerationReview, out var moderationReviewResource) &&
            resourceMap.TryGetValue(ConsolePermissions.ModerationAction, out var moderationActionResource))
        {
            var reviewRoleIds = await db.Queryable<RoleConsoleResource>()
                .Where(item => item.ConsoleResourceId == moderationReviewResource.Id && !item.IsDeleted)
                .Select(item => item.RoleId)
                .Distinct()
                .ToListAsync();
            foreach (var roleId in reviewRoleIds)
            {
                var existingActionGrant = await db.Queryable<RoleConsoleResource>()
                    .FirstAsync(item => item.RoleId == roleId && item.ConsoleResourceId == moderationActionResource.Id);
                if (existingActionGrant == null)
                {
                    await db.Insertable(new RoleConsoleResource
                    {
                        Id = SnowFlakeSingle.Instance.NextId(),
                        RoleId = roleId,
                        ConsoleResourceId = moderationActionResource.Id,
                        IsDeleted = false,
                        CreateBy = "System",
                        CreateId = 0,
                        ModifyBy = "System",
                        ModifyId = 0,
                        ModifyTime = DateTime.UtcNow
                    }).ExecuteCommandAsync();
                }
            }
        }

        var defaultRoleIds = new[] { 10000L, 10001L };
        var allResources = resourceMap.Values.ToList();

        foreach (var roleId in defaultRoleIds)
        {
            foreach (var resource in allResources)
            {
                var existing = await db.Queryable<RoleConsoleResource>()
                    .FirstAsync(item => item.RoleId == roleId && item.ConsoleResourceId == resource.Id);

                if (existing == null)
                {
                    await db.Insertable(new RoleConsoleResource
                    {
                        Id = 630000 + (roleId * 1000) + resource.Id,
                        RoleId = roleId,
                        ConsoleResourceId = resource.Id,
                        IsDeleted = false,
                        DeletedAt = null,
                        DeletedBy = null,
                        CreateBy = "System",
                        CreateId = 0,
                        ModifyBy = "System",
                        ModifyId = 0,
                        ModifyTime = DateTime.UtcNow
                    }).ExecuteCommandAsync();
                    continue;
                }

                await db.Updateable<RoleConsoleResource>()
                    .SetColumns(item => new RoleConsoleResource
                    {
                        IsDeleted = false,
                        DeletedAt = null,
                        DeletedBy = null,
                        ModifyBy = "System",
                        ModifyId = 0,
                        ModifyTime = DateTime.UtcNow
                    })
                    .Where(item => item.Id == existing.Id)
                    .ExecuteCommandAsync();
            }
        }

        await RevokeTestRoleConsoleAccessAsync(db);
    }

    private static async Task RevokeTestRoleConsoleAccessAsync(ISqlSugarClient db)
    {
        const long testRoleId = 10002L;
        var assignments = await db.Queryable<RoleConsoleResource>()
            .Where(item => item.RoleId == testRoleId && !item.IsDeleted)
            .ToListAsync();

        if (assignments.Count == 0)
        {
            return;
        }

        var now = DateTime.UtcNow;
        foreach (var assignment in assignments)
        {
            assignment.IsDeleted = true;
            assignment.DeletedAt = now;
            assignment.DeletedBy = "System";
            assignment.ModifyBy = "System";
            assignment.ModifyId = 0;
            assignment.ModifyTime = now;
        }

        await db.Updateable(assignments).ExecuteCommandAsync();
        WriteSeedEvent("dbmigrate.seed.permissions_revoked", assignments.Count);
    }

    private static async Task EnsureConsoleAuthorizationTablesAsync(ISqlSugarClient db)
    {
        if (db.CurrentConnectionConfig.DbType != SqlSugar.DbType.Sqlite)
        {
            return;
        }

        await EnsureNullableSoftDeleteColumnsAsync<ConsoleResource>(db);
        await EnsureNullableSoftDeleteColumnsAsync<RoleConsoleResource>(db);
        await EnsureNullableSoftDeleteColumnsAsync<ConsoleResourceApiModule>(db);
    }

    private static async Task EnsureNullableSoftDeleteColumnsAsync<TEntity>(ISqlSugarClient db)
        where TEntity : class, new()
    {
        var entityInfo = db.EntityMaintenance.GetEntityInfo<TEntity>();
        var tableName = entityInfo.DbTableName;
        if (!db.DbMaintenance.IsAnyTable(tableName, false))
        {
            return;
        }

        var columnInfo = GetSqliteTableColumns(db, tableName);
        if (columnInfo.Count == 0)
        {
            return;
        }

        var deletedAtNeedsFix = columnInfo.TryGetValue("DeletedAt", out var deletedAt) && deletedAt.IsNotNull;
        var deletedByNeedsFix = columnInfo.TryGetValue("DeletedBy", out var deletedBy) && deletedBy.IsNotNull;

        if (!deletedAtNeedsFix && !deletedByNeedsFix)
        {
            return;
        }

        var backupTableName = $"{tableName}__legacy_{DateTimeOffset.UtcNow.ToUnixTimeMilliseconds()}";

        await db.Ado.ExecuteCommandAsync($"ALTER TABLE {QuoteIdentifier(tableName)} RENAME TO {QuoteIdentifier(backupTableName)}");
        db.CodeFirst.InitTables<TEntity>();

        var backupColumns = GetSqliteTableColumns(db, backupTableName);
        var newColumns = GetSqliteTableColumns(db, tableName);
        var commonColumns = newColumns.Keys
            .Where(column => backupColumns.ContainsKey(column))
            .ToList();

        if (commonColumns.Count > 0)
        {
            var columnList = string.Join(", ", commonColumns.Select(QuoteIdentifier));
            await db.Ado.ExecuteCommandAsync(
                $"INSERT INTO {QuoteIdentifier(tableName)} ({columnList}) SELECT {columnList} FROM {QuoteIdentifier(backupTableName)}");
        }

        await db.Ado.ExecuteCommandAsync($"DROP TABLE {QuoteIdentifier(backupTableName)}");
        WriteSeedEvent("dbmigrate.seed.schema_repaired", 1);
    }

    private static Dictionary<string, SqliteColumnInfo> GetSqliteTableColumns(ISqlSugarClient db, string tableName)
    {
        var result = new Dictionary<string, SqliteColumnInfo>(StringComparer.OrdinalIgnoreCase);
        var schemaTable = db.Ado.GetDataTable($"PRAGMA table_info({QuoteIdentifier(tableName)})");

        foreach (DataRow row in schemaTable.Rows)
        {
            var columnName = row["name"]?.ToString();
            if (string.IsNullOrWhiteSpace(columnName))
            {
                continue;
            }

            var notNullValue = row["notnull"]?.ToString();
            result[columnName] = new SqliteColumnInfo(string.Equals(notNullValue, "1", StringComparison.Ordinal));
        }

        return result;
    }

    private static long BuildConsoleResourceApiModuleSeedId(long resourceId, long apiModuleId)
    {
        // 高位保留种子前缀，避免 ResourceId + ApiModuleId 的求和模式发生主键碰撞。
        return 6200000000L + (resourceId * 1000L) + (apiModuleId - 50000L);
    }

    private static string QuoteIdentifier(string identifier)
    {
        return $"\"{identifier.Replace("\"", "\"\"", StringComparison.Ordinal)}\"";
    }

    private sealed record SqliteColumnInfo(bool IsNotNull);
}
