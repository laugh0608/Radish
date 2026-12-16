using System.Globalization;
using System.Security.Claims;
using System.Text.Encodings.Web;
using Microsoft.AspNetCore.Authentication;
using Microsoft.Extensions.Options;
using Radish.Common.HttpContextTool;
using Radish.IService;
using Radish.Model;

namespace Radish.Api.Services;

public sealed class IntegrationApiKeyAuthenticationHandler(
    IOptionsMonitor<AuthenticationSchemeOptions> options,
    ILoggerFactory logger,
    UrlEncoder encoder,
    IntegrationApiKeyTransport transport,
    IIntegrationApiKeyService keys) : AuthenticationHandler<AuthenticationSchemeOptions>(options, logger, encoder)
{
    private IntegrationApiKeyAuthenticationResult? _result;

    protected override async Task<AuthenticateResult> HandleAuthenticateAsync()
    {
        if (!transport.IsSecure(Context))
            return AuthenticateResult.Fail("Integration credentials require HTTPS.");

        var values = Request.Headers[IntegrationApiKeyTransport.HeaderName];
        if (values.Count == 0)
            return AuthenticateResult.NoResult();
        if (values.Count != 1 || values[0] is not { Length: > 0 } secret)
            return AuthenticateResult.Fail("Invalid integration credentials.");

        _result = await keys.AuthenticateAsync(secret, Context.RequestAborted);
        if (_result is not { Status: IntegrationApiKeyAuthenticationStatus.Accepted, ApplicationId: { } applicationId })
            return AuthenticateResult.Fail("Integration credential request rejected.");

        var identity = new ClaimsIdentity(
            [
                new Claim(IntegrationApiKeyAccess.AuthenticationClaim, IntegrationApiKeyAccess.WikiCatalogScope),
                new Claim(IntegrationApiKeyAccess.ApplicationClaim, applicationId)
            ],
            Scheme.Name);
        return AuthenticateResult.Success(new AuthenticationTicket(new ClaimsPrincipal(identity), Scheme.Name));
    }

    protected override async Task HandleChallengeAsync(AuthenticationProperties properties)
    {
        var (status, code, description) = _result?.Status switch
        {
            IntegrationApiKeyAuthenticationStatus.Forbidden =>
                (StatusCodes.Status403Forbidden, "IntegrationApiKey.Forbidden", "应用未获公开目录访问授权。"),
            IntegrationApiKeyAuthenticationStatus.RateLimited =>
                (StatusCodes.Status429TooManyRequests, "IntegrationApiKey.RateLimited", "应用请求频率已达上限。"),
            _ => (StatusCodes.Status401Unauthorized, "IntegrationApiKey.Invalid", "缺少有效的 API Key。")
        };
        Response.StatusCode = status;
        Response.Headers.CacheControl = "no-store";
        if (status == StatusCodes.Status401Unauthorized)
            Response.Headers.WWWAuthenticate = IntegrationApiKeyAccess.AuthenticationScheme;
        if (_result is { RetryAfterSeconds: > 0 } limited)
            Response.Headers.RetryAfter = limited.RetryAfterSeconds.ToString(CultureInfo.InvariantCulture);
        await Response.WriteAsJsonAsync(new MessageModel<string>
        {
            StatusCode = status, Code = code, MessageInfo = description
        }, Context.RequestAborted);
    }
}
