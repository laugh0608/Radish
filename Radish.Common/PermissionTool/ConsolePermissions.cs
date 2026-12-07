using Radish.Common.HttpContextTool;
namespace Radish.Common.PermissionTool;

public static class ConsolePermissions
{
    public const string Access = "console.access";
    public const string DashboardView = "console.dashboard.view";
    public const string ApplicationsView = "console.applications.view";
    public const string ApplicationsCreate = "console.applications.create";
    public const string ApplicationsEdit = "console.applications.edit";
    public const string ApplicationsDelete = "console.applications.delete";
    public const string ApplicationsResetSecret = "console.applications.reset-secret";
    public const string IntegrationApiKeysView = "console.applications.api-keys.view";
    public const string IntegrationApiKeysManagePolicy = "console.applications.api-keys.manage-policy";
    public const string IntegrationApiKeysIssue = "console.applications.api-keys.issue";
    public const string IntegrationApiKeysRevoke = "console.applications.api-keys.revoke";
    public const string ProductsView = "console.products.view";
    public const string ProductsCreate = "console.products.create";
    public const string ProductsEdit = "console.products.edit";
    public const string ProductsDelete = "console.products.delete";
    public const string ProductsToggleSale = "console.products.toggle-sale";
    public const string OrdersView = "console.orders.view";
    public const string OrdersRetry = "console.orders.retry";
    public const string OrdersRemark = "console.orders.remark";
    public const string UsersView = "console.users.view";
    public const string UsersDisable = "console.users.disable";
    public const string CommunityBadgesView = "console.community-badges.view";
    public const string CommunityBadgesGrant = "console.community-badges.grant";
    public const string CommunityBadgesRules = "console.community-badges.rules";
    public const string ChannelDiscoverabilityView = "console.channel-discoverability.view";
    public const string ChannelDiscoverabilityManage = "console.channel-discoverability.manage";
    public const string BenefitsView = "console.benefits.view";
    public const string BenefitsRevoke = "console.benefits.revoke";
    public const string RolesView = "console.roles.view";
    public const string RolesCreate = "console.roles.create";
    public const string RolesEdit = "console.roles.edit";
    public const string RolesToggle = "console.roles.toggle";
    public const string RolesDelete = "console.roles.delete";
    public const string CategoriesView = "console.categories.view";
    public const string CategoriesCreate = "console.categories.create";
    public const string CategoriesEdit = "console.categories.edit";
    public const string CategoriesDelete = "console.categories.delete";
    public const string CategoriesRestore = "console.categories.restore";
    public const string CategoriesToggle = "console.categories.toggle";
    public const string CategoriesSort = "console.categories.sort";
    public const string TagsView = "console.tags.view";
    public const string TagsCreate = "console.tags.create";
    public const string TagsEdit = "console.tags.edit";
    public const string TagsDelete = "console.tags.delete";
    public const string TagsRestore = "console.tags.restore";
    public const string TagsToggle = "console.tags.toggle";
    public const string TagsSort = "console.tags.sort";
    public const string DocsView = "console.docs.view";
    public const string DocsPublish = "console.docs.publish";
    public const string DocsReview = "console.docs.review";
    public const string DocsArchive = "console.docs.archive";
    public const string DocsDelete = "console.docs.delete";
    public const string DocsRestore = "console.docs.restore";
    public const string DocsPermissions = "console.docs.permissions";
    public const string DocsRollback = "console.docs.rollback";
    public const string DocsImport = "console.docs.import";
    public const string DocsExport = "console.docs.export";
    public const string StickersView = "console.stickers.view";
    public const string StickersCreate = "console.stickers.create";
    public const string StickersEdit = "console.stickers.edit";
    public const string StickersDelete = "console.stickers.delete";
    public const string StickersToggle = "console.stickers.toggle";
    public const string StickersSort = "console.stickers.sort";
    public const string StickersBatchUpload = "console.stickers.batch-upload";
    public const string ModerationView = "console.moderation.view";
    public const string ModerationReview = "console.moderation.review";
    public const string ModerationAppeal = "console.moderation.appeal";
    public const string ModerationAction = "console.moderation.action";
    public const string CoinsView = "console.coins.view";
    public const string CoinsAdjust = "console.coins.adjust";
    public const string ExperienceView = "console.experience.view";
    public const string ExperienceAdjust = "console.experience.adjust";
    public const string ExperienceFreeze = "console.experience.freeze";
    public const string ExperienceRecalculate = "console.experience.recalculate";
    public const string SystemConfigView = "console.system-config.view";
    public const string SystemConfigCreate = "console.system-config.create";
    public const string SystemConfigEdit = "console.system-config.edit";
    public const string SystemConfigDelete = "console.system-config.delete";
    public const string HangfireView = "console.hangfire.view";
    public const string HangfireReplay = "console.hangfire.replay";
    public const string LogsView = "console.logs.view";
    public const string LogsExport = "console.logs.export";
    public const string LogsAudit = "console.logs.audit";
    public const string AlertsView = "console.alerts.view";
    public const string AlertsManage = "console.alerts.manage";

    private static readonly IReadOnlyDictionary<string, string[]> ApiPermissionMappings =
        new Dictionary<string, string[]>(StringComparer.OrdinalIgnoreCase)
        {
            ["/api/v1/RuntimeLogConsole/Query"] = new[] { LogsView },
            ["/api/v1/RuntimeLogConsole/Detail"] = new[] { LogsView },
            ["/api/v1/RuntimeLogConsole/History"] = new[] { LogsView },
            ["/api/v1/RuntimeLogConsole/Pipeline"] = new[] { LogsView, AlertsView },
            ["/api/v1/RuntimeLogConsole/Audit"] = new[] { LogsAudit },
            ["/api/v1/RuntimeLogConsole/Export"] = new[] { LogsExport },
            ["/api/v1/RuntimeLogConsole/Alerts"] = new[] { AlertsView },
            ["/api/v1/RuntimeLogConsole/Transition"] = new[] { AlertsManage },
            ["/api/v1/Role/GetRoleList"] = new[] { RolesView },
            ["/api/v1/Role/GetRoleById"] = new[] { RolesView, RolesEdit },
            ["/api/v1/Role/CreateRole"] = new[] { RolesCreate },
            ["/api/v1/Role/UpdateRole"] = new[] { RolesEdit },
            ["/api/v1/Role/DeleteRole"] = new[] { RolesDelete },
            ["/api/v1/Role/ToggleRoleStatus"] = new[] { RolesToggle },
            ["/api/v1/ConsoleAuthorization/GetResourceTree"] = new[] { RolesView, RolesEdit },
            ["/api/v1/ConsoleAuthorization/GetRoleAuthorization"] = new[] { RolesView, RolesEdit },
            ["/api/v1/ConsoleAuthorization/GetRolePermissionPreview"] = new[] { RolesView, RolesEdit },
            ["/api/v1/ConsoleAuthorization/SaveRoleAuthorization"] = new[] { RolesEdit },
            ["/api/v1/Category/GetPage"] = new[] { CategoriesView },
            ["/api/v1/Category/Create"] = new[] { CategoriesCreate },
            ["/api/v1/Category/Update/.+"] = new[] { CategoriesEdit },
            ["/api/v1/Category/Delete/.+"] = new[] { CategoriesDelete },
            ["/api/v1/Category/Restore/.+"] = new[] { CategoriesRestore },
            ["/api/v1/Category/ToggleStatus/.+"] = new[] { CategoriesToggle },
            ["/api/v1/Category/UpdateSort/.+"] = new[] { CategoriesSort },
            ["/api/v1/User/DisableAccount/\\d+"] = new[] { UsersDisable },
            ["/api/v1/User/GetUserList"] = new[] { UsersView },
            ["/api/v1/CommunityBadge/AdminGetUser"] = new[] { CommunityBadgesView },
            ["/api/v1/CommunityBadge/AdminChangeGrant"] = new[] { CommunityBadgesGrant },
            ["/api/v1/CommunityBadge/AdminGetRule"] = new[] { CommunityBadgesRules },
            ["/api/v1/CommunityBadge/AdminSetRule"] = new[] { CommunityBadgesRules },
            ["/api/v1/User/GetUserById/\\d+"] = new[] { UsersView },
            ["/api/v1/ChannelDiscoverability/GetPage"] = new[] { ChannelDiscoverabilityView },
            ["/api/v1/ChannelDiscoverability/GetById"] = new[] { ChannelDiscoverabilityView },
            ["/api/v1/ChannelDiscoverability/GetHistory"] = new[] { ChannelDiscoverabilityView },
            ["/api/v1/ChannelDiscoverability/UpdateVisibility/.+"] = new[] { ChannelDiscoverabilityManage },
            ["/api/v1/Client/GetClients"] = new[] { ApplicationsView },
            ["/api/v1/Client/GetClient/.+"] = new[] { ApplicationsView, ApplicationsEdit },
            ["/api/v1/Client/CreateClient"] = new[] { ApplicationsCreate },
            ["/api/v1/Client/UpdateClient/.+"] = new[] { ApplicationsEdit },
            ["/api/v1/Client/DeleteClient/.+"] = new[] { ApplicationsDelete },
            ["/api/v1/Client/ResetClientSecret/.+"] = new[] { ApplicationsResetSecret },
            ["/api/v1/IntegrationApiKey/GetPolicy/.+"] = new[] { ApplicationsView, IntegrationApiKeysView },
            ["/api/v1/IntegrationApiKey/SetPolicy/.+"] = new[] { ApplicationsView, IntegrationApiKeysManagePolicy },
            ["/api/v1/IntegrationApiKey/Issue/.+"] = new[] { ApplicationsView, IntegrationApiKeysIssue },
            ["/api/v1/IntegrationApiKey/Rotate/.+/.+"] = new[] { ApplicationsView, IntegrationApiKeysIssue },
            ["/api/v1/IntegrationApiKey/Revoke/.+/.+"] = new[] { ApplicationsView, IntegrationApiKeysRevoke },
            ["/api/v1/Shop/GetCategories"] = new[] { ProductsView },
            ["/api/v1/Shop/AdminGetProducts"] = new[] { ProductsView },
            ["/api/v1/Shop/AdminGetProduct/\\d+"] = new[] { ProductsView },
            ["/api/v1/Shop/CreateProduct"] = new[] { ProductsCreate },
            ["/api/v1/Shop/UpdateProduct"] = new[] { ProductsEdit },
            ["/api/v1/Shop/DeleteProduct/.+"] = new[] { ProductsDelete },
            ["/api/v1/Shop/PutOnSale/.+"] = new[] { ProductsToggleSale },
            ["/api/v1/Shop/TakeOffSale/.+"] = new[] { ProductsToggleSale },
            ["/api/v1/Shop/AdminGetOrders"] = new[] { OrdersView },
            ["/api/v1/Shop/AdminGetOrder/.+"] = new[] { OrdersView },
            ["/api/v1/Shop/AdminGetEntitlementOperations"] = new[] { BenefitsView },
            ["/api/v1/Shop/AdminGetUserBenefits"] = new[] { BenefitsView },
            ["/api/v1/Shop/AdminRevokeBenefit/.+"] = new[] { BenefitsRevoke },
            ["/api/v1/Shop/RetryGrantBenefit/.+"] = new[] { OrdersRetry },
            ["/api/v1/Shop/AdminRemarkOrder/.+"] = new[] { OrdersRemark },
            ["/api/v1/Tag/GetPage"] = new[] { TagsView },
            ["/api/v1/Tag/Create"] = new[] { TagsCreate },
            ["/api/v1/Tag/Update/.+"] = new[] { TagsEdit },
            ["/api/v1/Tag/Delete/.+"] = new[] { TagsDelete },
            ["/api/v1/Tag/Restore/.+"] = new[] { TagsRestore },
            ["/api/v1/Tag/ToggleStatus/.+"] = new[] { TagsToggle },
            ["/api/v1/Tag/UpdateSort/.+"] = new[] { TagsSort },
            ["/api/v1/Wiki/AdminGetList"] = new[] { DocsView },
            ["/api/v1/Wiki/AdminGetTree"] = new[] { DocsView },
            ["/api/v1/Wiki/AdminGetById/\\d+"] = new[] { DocsView },
            ["/api/v1/Wiki/AdminGetGovernanceHistory/\\d+"] = new[] { DocsView },
            ["/api/v1/Wiki/AdminGetReviewQueue"] = new[] { DocsReview },
            ["/api/v1/Wiki/AdminGetDraftById/\\d+"] = new[] { DocsReview },
            ["/api/v1/Wiki/AdminReviewDraft/\\d+"] = new[] { DocsReview },
            ["/api/v1/Wiki/GetRevisionList/\\d+"] = new[] { DocsView },
            ["/api/v1/Wiki/GetRevisionDetail/\\d+"] = new[] { DocsView },
            ["/api/v1/Wiki/Publish/\\d+"] = new[] { DocsPublish },
            ["/api/v1/Wiki/Unpublish/\\d+"] = new[] { DocsPublish },
            ["/api/v1/Wiki/Archive/\\d+"] = new[] { DocsArchive },
            ["/api/v1/Wiki/Delete/\\d+"] = new[] { DocsDelete },
            ["/api/v1/Wiki/Restore/\\d+"] = new[] { DocsRestore },
            ["/api/v1/Wiki/UpdateAccessPolicy/\\d+"] = new[] { DocsPermissions },
            ["/api/v1/Wiki/Rollback/\\d+"] = new[] { DocsRollback },
            ["/api/v1/Wiki/ImportMarkdown"] = new[] { DocsImport },
            ["/api/v1/Wiki/ExportMarkdown/\\d+"] = new[] { DocsExport },
            ["/api/v1/Sticker/GetAdminGroups"] = new[] { StickersView },
            ["/api/v1/Sticker/CreateGroup"] = new[] { StickersCreate },
            ["/api/v1/Sticker/UpdateGroup/.+"] = new[] { StickersEdit, StickersToggle },
            ["/api/v1/Sticker/DeleteGroup/.+"] = new[] { StickersDelete },
            ["/api/v1/Sticker/CheckGroupCode"] = new[] { StickersCreate, StickersEdit },
            ["/api/v1/Sticker/CheckStickerCode"] = new[] { StickersCreate, StickersEdit },
            ["/api/v1/Sticker/NormalizeCode"] = new[] { StickersBatchUpload },
            ["/api/v1/Sticker/GetGroupStickers/.+"] = new[] { StickersView },
            ["/api/v1/Sticker/AddSticker"] = new[] { StickersCreate },
            ["/api/v1/Sticker/BatchAddStickers"] = new[] { StickersBatchUpload },
            ["/api/v1/Sticker/UpdateSticker/.+"] = new[] { StickersEdit },
            ["/api/v1/Sticker/DeleteSticker/.+"] = new[] { StickersDelete },
            ["/api/v1/Sticker/BatchUpdateSort"] = new[] { StickersSort },
            ["/api/v1/ContentModeration/GetCaseQueue"] = new[] { ModerationView },
            ["/api/v1/ContentModeration/GetCase/.+"] = new[] { ModerationView },
            ["/api/v1/ContentModeration/GetCaseEvents"] = new[] { ModerationView },
            ["/api/v1/ContentModeration/CaptureEvidence"] = new[] { ModerationReview },
            ["/api/v1/ContentModeration/ReviewCase"] = new[] { ModerationReview },
            ["/api/v1/ContentModeration/GetAppealQueue"] = new[] { ModerationView },
            ["/api/v1/ContentModeration/GetAppeal/.+"] = new[] { ModerationAppeal },
            ["/api/v1/ContentModeration/GetAppealEvents"] = new[] { ModerationAppeal },
            ["/api/v1/ContentModeration/StartAppealReview"] = new[] { ModerationAppeal },
            ["/api/v1/ContentModeration/CaptureAppealEvidence"] = new[] { ModerationAppeal },
            ["/api/v1/ContentModeration/ReviewAppeal"] = new[] { ModerationAppeal },
            ["/api/v1/ContentModeration/ExecuteAppealRelief"] = new[] { ModerationAction },
            ["/api/v1/ContentModeration/ApplyCorrectiveAction"] = new[] { ModerationAction },
            ["/api/v1/Coin/GetBalanceByUserId"] = new[] { CoinsView },
            ["/api/v1/Coin/AdminGetTransactions"] = new[] { CoinsView },
            ["/api/v1/Coin/AdminAdjustBalance"] = new[] { CoinsAdjust },
            ["/api/v1/Experience/GetUserExperience/.+"] = new[] { ExperienceView },
            ["/api/v1/Experience/GetUserDailyStats/.+"] = new[] { ExperienceView },
            ["/api/v1/Experience/GetLevelConfigs"] = new[] { ExperienceView },
            ["/api/v1/Experience/GetUserGovernanceActions/.+"] = new[] { ExperienceView },
            ["/api/v1/Experience/GetUserTransactions/.+"] = new[] { ExperienceView },
            ["/api/v1/Experience/AdminAdjustExperience"] = new[] { ExperienceAdjust },
            ["/api/v1/Experience/AdminFreezeExperience"] = new[] { ExperienceFreeze },
            ["/api/v1/Experience/AdminUnfreezeExperience"] = new[] { ExperienceFreeze },
            ["/api/v1/Experience/AdminRecordGovernanceReview"] = new[] { ExperienceFreeze },
            ["/api/v1/Experience/RecalculateLevelConfigs"] = new[] { ExperienceRecalculate },
            ["/api/v1/SystemConfig/GetSystemConfigs"] = new[] { SystemConfigView },
            ["/api/v1/SystemConfig/GetConfigCategories"] = new[] { SystemConfigView },
            ["/api/v1/SystemConfig/GetConfigById"] = new[] { SystemConfigView, SystemConfigEdit },
            ["/api/v1/SystemConfig/CreateConfig"] = new[] { SystemConfigCreate },
            ["/api/v1/SystemConfig/UpdateConfig"] = new[] { SystemConfigEdit },
            ["/api/v1/SystemConfig/RestoreConfigDefault"] = new[] { SystemConfigEdit },
            ["/api/v1/SystemConfig/DeleteConfig"] = new[] { SystemConfigDelete },
            ["/api/v1/Statistics/GetDashboardStats"] = new[] { DashboardView },
            ["/api/v1/Statistics/GetOrderTrend"] = new[] { DashboardView },
            ["/api/v1/Statistics/GetProductSalesRanking"] = new[] { DashboardView },
            ["/api/v1/Statistics/GetUserLevelDistribution"] = new[] { DashboardView },
            ["/hangfire(/.*)?"] = new[] { HangfireView },
            ["/api/v1/HangfireSession/Create"] = new[] { HangfireView },
            ["/api/v1/ReliableOutbox/Replay"] = new[] { HangfireReplay },
            ["/api/v1/ReliableOutbox/GetDeadLetters"] = new[] { HangfireView },
        };

    private static readonly string[] AdminDefaultPermissions =
    {
        Access,
        DashboardView,
        ApplicationsView,
        ApplicationsCreate,
        ApplicationsEdit,
        ApplicationsDelete,
        ApplicationsResetSecret,
        IntegrationApiKeysView,
        IntegrationApiKeysManagePolicy,
        IntegrationApiKeysIssue,
        IntegrationApiKeysRevoke,
        ProductsView,
        ProductsCreate,
        ProductsEdit,
        ProductsDelete,
        ProductsToggleSale,
        OrdersView,
        OrdersRetry,
        OrdersRemark,
        UsersView,
        UsersDisable,
        CommunityBadgesView,
        CommunityBadgesGrant,
        CommunityBadgesRules,
        ChannelDiscoverabilityView,
        ChannelDiscoverabilityManage,
        BenefitsView,
        BenefitsRevoke,
        RolesView,
        RolesCreate,
        RolesEdit,
        RolesToggle,
        RolesDelete,
        CategoriesView,
        CategoriesCreate,
        CategoriesEdit,
        CategoriesDelete,
        CategoriesRestore,
        CategoriesToggle,
        CategoriesSort,
        TagsView,
        TagsCreate,
        TagsEdit,
        TagsDelete,
        TagsRestore,
        TagsToggle,
        TagsSort,
        DocsView,
        DocsPublish,
        DocsReview,
        DocsArchive,
        DocsDelete,
        DocsRestore,
        DocsPermissions,
        DocsRollback,
        DocsImport,
        DocsExport,
        StickersView,
        StickersCreate,
        StickersEdit,
        StickersDelete,
        StickersToggle,
        StickersSort,
        StickersBatchUpload,
        ModerationView,
        ModerationReview,
        ModerationAppeal,
        ModerationAction,
        CoinsView,
        CoinsAdjust,
        ExperienceView,
        ExperienceAdjust,
        ExperienceFreeze,
        ExperienceRecalculate,
        SystemConfigView,
        SystemConfigCreate,
        SystemConfigEdit,
        SystemConfigDelete,
        HangfireView,
        HangfireReplay,
        LogsView,
        LogsExport,
        LogsAudit,
        AlertsView,
        AlertsManage,
    };

    public static IReadOnlyCollection<string> GetDefaultPermissions(IReadOnlyCollection<string> roleNames)
    {
        if (roleNames.Count <= 0)
        {
            return Array.Empty<string>();
        }

        if (roleNames.Contains(UserRoles.System, StringComparer.OrdinalIgnoreCase) ||
            roleNames.Contains(UserRoles.Admin, StringComparer.OrdinalIgnoreCase))
        {
            return AdminDefaultPermissions;
        }

        return Array.Empty<string>();
    }

    public static IReadOnlyCollection<string> GetPermissionsByApiUrl(string? apiUrl)
    {
        if (string.IsNullOrWhiteSpace(apiUrl))
        {
            return Array.Empty<string>();
        }

        var normalizedApiUrl = apiUrl.Trim();
        if (ApiPermissionMappings.TryGetValue(normalizedApiUrl, out var permissions))
        {
            return permissions;
        }

        return ApiPermissionMappings
            .Where(mapping => PermissionUrlMatcher.IsMatch(normalizedApiUrl, mapping.Key))
            .SelectMany(mapping => mapping.Value)
            .Distinct(StringComparer.OrdinalIgnoreCase)
            .ToArray();
    }

    public static bool IsConsoleOperationalPermission(string? permissionKey)
    {
        return !string.IsNullOrWhiteSpace(permissionKey) &&
               permissionKey.StartsWith("console.", StringComparison.OrdinalIgnoreCase) &&
               !string.Equals(permissionKey, Access, StringComparison.OrdinalIgnoreCase);
    }
}
