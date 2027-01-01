using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.Filters;
using Radish.Common.HttpContextTool;

namespace Radish.Api.Filters;

[AttributeUsage(AttributeTargets.Class | AttributeTargets.Method)]
public sealed class RequireIntegrationApiKeyTransportAttribute : Attribute, IAuthorizationFilter
{
    public void OnAuthorization(AuthorizationFilterContext context)
    {
        var transport = context.HttpContext.RequestServices.GetRequiredService<IntegrationApiKeyTransport>();
        if (!transport.IsSecure(context.HttpContext))
            context.Result = new StatusCodeResult(StatusCodes.Status400BadRequest);
    }
}
