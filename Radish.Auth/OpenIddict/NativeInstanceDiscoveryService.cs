namespace Radish.Auth.OpenIddict;

public sealed record NativeInstanceVo(
    string VoInstanceId,
    string VoIssuer)
{
    public string VoProduct => "radish";
    public int VoProtocolMin => 1;
    public int VoProtocolMax => 1;
    public IReadOnlyList<string> VoCapabilities { get; } = ["oidc-code-s256", "authorization-response-iss"];
}

public interface INativeInstanceDiscoveryService
{
    bool IsEnabled { get; }
    NativeInstanceVo? Instance { get; }
}

/// <summary>启动时固定部署身份。请求头和内部代理地址不能决定对外签发方。</summary>
public sealed class NativeInstanceDiscoveryService : INativeInstanceDiscoveryService
{
    public bool IsEnabled { get; }
    public NativeInstanceVo? Instance { get; }

    public NativeInstanceDiscoveryService(IConfiguration configuration)
    {
        var id = configuration["NativeConnection:InstanceId"];
        IsEnabled = !string.IsNullOrWhiteSpace(id);
        if (!IsEnabled || !Guid.TryParseExact(id, "D", out var instanceId) || instanceId == Guid.Empty)
        {
            return;
        }

        var issuer = ParseOrigin(configuration["OpenIddict:Server:Issuer"]);
        var publicUrl = configuration["RADISH_PUBLIC_URL"];
        if (issuer is null || (!string.IsNullOrWhiteSpace(publicUrl) && ParseOrigin(publicUrl) != issuer))
        {
            return;
        }

        Instance = new NativeInstanceVo(instanceId.ToString("D"), issuer.AbsoluteUri);
    }

    private static Uri? ParseOrigin(string? value)
    {
        if (!Uri.TryCreate(value, UriKind.Absolute, out var uri) || uri.Scheme != Uri.UriSchemeHttps ||
            uri.HostNameType != UriHostNameType.Dns || uri.Port == 0 || uri.Host.EndsWith('.') ||
            value.Contains('@') || !uri.IsWellFormedOriginalString())
        {
            return null;
        }

        // 同时核对原始地址，避免路径规范化把前缀折叠成根路径。
        var authority = uri.GetLeftPart(UriPartial.Authority);
        var origin = value.EndsWith('/') ? value[..^1] : value;
        var matches = origin.Equals(authority, StringComparison.OrdinalIgnoreCase) ||
                      (uri.IsDefaultPort && origin.Equals(authority + ":443", StringComparison.OrdinalIgnoreCase));
        return matches ? uri : null;
    }
}
