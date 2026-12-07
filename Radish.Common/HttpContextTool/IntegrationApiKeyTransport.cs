using System.Net;
using Microsoft.AspNetCore.Http;

namespace Radish.Common.HttpContextTool;

public sealed class IntegrationApiKeyTransport(IEnumerable<string> trustedNetworks)
{
    public const string HeaderName = "X-Radish-Api-Key";
    private readonly IPNetwork[] _networks = trustedNetworks.Select(IPNetwork.Parse).ToArray();

    public bool IsSecure(HttpContext context)
    {
        if (context.Request.IsHttps)
            return true;

        var proto = context.Request.Headers["X-Forwarded-Proto"];
        if (proto.Count != 1 || !string.Equals(proto[0], "https", StringComparison.OrdinalIgnoreCase) ||
            context.Connection.RemoteIpAddress is not { } peer)
            return false;

        var address = peer.IsIPv4MappedToIPv6 ? peer.MapToIPv4() : peer;
        return _networks.Any(network => network.Contains(address));
    }

    public static bool RequiresSecureIngress(HttpRequest request)
    {
        if (request.Headers.ContainsKey(HeaderName))
            return true;

        if (!request.Path.StartsWithSegments("/api", out var remaining))
            return false;
        var segments = remaining.Value?.Split('/', StringSplitOptions.RemoveEmptyEntries);
        return segments is { Length: >= 2 } &&
            string.Equals(segments[1], "IntegrationApiKey", StringComparison.OrdinalIgnoreCase);
    }
}
