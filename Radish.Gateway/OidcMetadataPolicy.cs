namespace Radish.Gateway;

public static class OidcMetadataPolicy
{
    private const string Discovery = "/.well-known/openid-configuration";
    private const string Jwks = "/.well-known/jwks";

    public static IApplicationBuilder UseOidcMetadataPolicy(this IApplicationBuilder app, IConfiguration configuration)
    {
        var publicUrl = configuration["RADISH_PUBLIC_URL"];
        var origin = ParseOrigin(string.IsNullOrWhiteSpace(publicUrl)
            ? configuration["GatewayService:PublicUrl"]
            : publicUrl);

        return app.Use((context, next) =>
        {
            var request = context.Request;
            if (!request.Path.StartsWithSegments("/.well-known"))
            {
                return next(context);
            }

            var path = request.Path.Value;
            if (path is not (Discovery or Jwks))
            {
                // ASP.NET 路由忽略大小写和末尾斜杠，不能让这些变体绕过公开源校验。
                var candidate = path?.TrimEnd('/');
                if (!string.Equals(candidate, Discovery, StringComparison.OrdinalIgnoreCase) &&
                    !string.Equals(candidate, Jwks, StringComparison.OrdinalIgnoreCase))
                {
                    return next(context);
                }
                context.Response.StatusCode = StatusCodes.Status404NotFound;
            }
            else if (!HttpMethods.IsGet(request.Method))
            {
                // 只在 YARP 中限定 GET 会让其他方法命中前端 catch-all。
                context.Response.StatusCode = StatusCodes.Status405MethodNotAllowed;
                context.Response.Headers.Allow = HttpMethods.Get;
            }
            else if (origin is null)
            {
                context.Response.StatusCode = StatusCodes.Status503ServiceUnavailable;
            }
            else if (!request.IsHttps || request.PathBase.HasValue || !MatchesAuthority(request.Host.Value, origin))
            {
                context.Response.StatusCode = StatusCodes.Status400BadRequest;
            }
            else
            {
                // OpenIddict 按请求基址生成 jwks_uri，YARP 使用校验后的规范 Host 重建转发头。
                request.Host = new HostString(origin.Authority);
                return next(context);
            }
            return Task.CompletedTask;
        });
    }

    private static Uri? ParseOrigin(string? value)
    {
        if (!Uri.TryCreate(value, UriKind.Absolute, out var uri) || uri.Scheme != Uri.UriSchemeHttps ||
            uri.Port == 0 || !uri.IsWellFormedOriginalString() || value.Contains('@'))
        {
            return null;
        }

        // 检查原始输入，防止路径被 Uri 规范化为根目录后误通过。
        var authority = value["https://".Length..];
        return MatchesAuthority(authority.EndsWith('/') ? authority[..^1] : authority, uri) ? uri : null;
    }

    private static bool MatchesAuthority(string? value, Uri origin) =>
        origin.Authority.Equals(value, StringComparison.OrdinalIgnoreCase) ||
        (origin.IsDefaultPort && (origin.Authority + ":443").Equals(value, StringComparison.OrdinalIgnoreCase));
}
