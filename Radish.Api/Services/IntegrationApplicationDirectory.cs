using System.Text.Json;
using Microsoft.EntityFrameworkCore;
using OpenIddict.Abstractions;
using OpenIddict.EntityFrameworkCore.Models;
using Radish.Auth.OpenIddict;
using Radish.IService;

namespace Radish.Api.Services;

public sealed class IntegrationApplicationDirectory(AuthOpenIddictDbContext db) : IIntegrationApplicationDirectory
{
    public async Task<bool> IsEligibleAsync(string applicationId, CancellationToken cancellationToken = default)
    {
        var application = await db.Set<OpenIddictEntityFrameworkCoreApplication>().AsNoTracking()
            .Where(item => item.Id == applicationId && item.ClientType == OpenIddictConstants.ClientTypes.Confidential)
            .Select(item => new { item.Permissions, item.Properties }).SingleOrDefaultAsync(cancellationToken);
        if (application?.Permissions == null)
            return false;

        using var permissions = JsonDocument.Parse(application.Permissions);
        if (!permissions.RootElement.EnumerateArray().Any(item =>
                item.ValueEquals(OpenIddictConstants.Permissions.GrantTypes.ClientCredentials)))
            return false;

        if (application.Properties == null)
            return true;
        using var properties = JsonDocument.Parse(application.Properties);
        if (properties.RootElement.TryGetProperty("status", out var status) &&
            status.ValueKind == JsonValueKind.String && string.Equals(status.GetString(), "Disabled", StringComparison.OrdinalIgnoreCase))
            return false;
        return !properties.RootElement.TryGetProperty("IsDeleted", out var deleted) ||
            deleted.ValueKind == JsonValueKind.False || deleted.ValueKind == JsonValueKind.String && deleted.ValueEquals("false");
    }
}
