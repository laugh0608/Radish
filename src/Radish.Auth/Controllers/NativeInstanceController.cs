using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Radish.Auth.OpenIddict;

namespace Radish.Auth.Controllers;

public sealed class NativeInstanceController(INativeInstanceDiscoveryService discovery) : ControllerBase
{
    [AllowAnonymous]
    [HttpGet("~/connect/radish-instance")]
    [ResponseCache(NoStore = true, Location = ResponseCacheLocation.None)]
    public ActionResult<NativeInstanceVo> GetInstance()
    {
        if (!discovery.IsEnabled)
        {
            return NotFound();
        }

        return discovery.Instance is { } instance
            ? Ok(instance)
            : StatusCode(StatusCodes.Status503ServiceUnavailable);
    }
}
