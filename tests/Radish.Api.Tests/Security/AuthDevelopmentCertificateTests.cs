using System;
using System.IO;
using System.Linq;
using System.Security.Cryptography.X509Certificates;
using Microsoft.Extensions.Configuration;
using Radish.Common.CoreTool;
using Shouldly;
using Xunit;

namespace Radish.Api.Tests.Security;

public sealed class AuthDevelopmentCertificateTests
{
    [Theory]
    [InlineData("Signing", X509KeyUsageFlags.DigitalSignature)]
    [InlineData("Encryption", X509KeyUsageFlags.KeyEncipherment)]
    public void DefaultAuthCertificate_ShouldBeUsableByOpenIddict(string purpose, X509KeyUsageFlags usage)
    {
        var root = AppPathTool.GetSolutionRootOrBasePath();
        var auth = Path.Combine(root, "src", "Radish.Auth");
        // 只读仓库默认配置，避免本机覆盖掩盖已过期或无法加载的开发证书。
        using var settings = File.OpenRead(Path.Combine(auth, "appsettings.json"));
        var section = new ConfigurationBuilder().AddJsonStream(settings).Build()
            .GetRequiredSection("OpenIddict:Encryption");
        section.GetValue<bool>("UseDevelopmentKeys").ShouldBeFalse();
        var path = Path.GetFullPath(section[$"{purpose}CertificatePath"].ShouldNotBeNull(), auth);
        path.ShouldBe(Path.Combine(root, "certs", "dev-auth-cert.pfx"));

        using var certificate = X509CertificateLoader.LoadPkcs12FromFile(path, section[$"{purpose}CertificatePassword"]);
        var now = TimeProvider.System.GetUtcNow().UtcDateTime;
        certificate.NotBefore.ToUniversalTime().ShouldBeLessThanOrEqualTo(now);
        certificate.NotAfter.ToUniversalTime().ShouldBeGreaterThan(now, $"请轮换本地 Auth {purpose} 开发证书");
        using var key = certificate.GetRSAPrivateKey();
        key.ShouldNotBeNull();
        var keyUsage = certificate.Extensions.OfType<X509KeyUsageExtension>().SingleOrDefault();
        if (keyUsage != null) keyUsage.KeyUsages.HasFlag(usage).ShouldBeTrue();
    }
}
