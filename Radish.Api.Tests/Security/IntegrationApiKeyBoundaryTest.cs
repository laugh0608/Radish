using System.Collections.Generic;
using System.IO;
using System.Net;
using System.Security.Claims;
using System.Text;
using System.Text.Encodings.Web;
using System.Threading.Tasks;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Http;
using Microsoft.Data.Sqlite;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging.Abstractions;
using Microsoft.Extensions.Options;
using Moq;
using OpenIddict.EntityFrameworkCore.Models;
using Radish.Api.Services;
using Radish.Auth.OpenIddict;
using Radish.Common.HttpContextTool;
using Radish.Common.LogTool;
using Radish.Extension.AuditLogExtension;
using Radish.IService;
using Radish.IService.Base;
using Radish.Model.LogModels;
using Radish.Model;
using Radish.Model.ViewModels;
using Xunit;

namespace Radish.Api.Tests.Security;

public sealed class IntegrationApiKeyBoundaryTest
{
    [Fact]
    public void Transport_ShouldRequireTlsOrAConfiguredForwardingPeer()
    {
        var context = new DefaultHttpContext();
        var transport = new IntegrationApiKeyTransport(["127.0.0.1/32"]);
        context.Request.Scheme = "http";
        context.Request.Headers["X-Forwarded-Proto"] = "https";
        context.Connection.RemoteIpAddress = IPAddress.Parse("192.0.2.4");
        Assert.False(transport.IsSecure(context));
        context.Connection.RemoteIpAddress = IPAddress.Parse("::ffff:127.0.0.1");
        Assert.True(transport.IsSecure(context));
        context.Request.Headers["X-Forwarded-Proto"] = "https,http";
        Assert.False(transport.IsSecure(context));
        context.Request.Scheme = "https";
        Assert.True(transport.IsSecure(context));
    }

    [Fact]
    public async Task MachinePrincipal_ShouldCarryApplicationAndCatalogScopeOnly()
    {
        var keys = new Mock<IIntegrationApiKeyService>();
        keys.Setup(item => item.AuthenticateAsync("synthetic", It.IsAny<System.Threading.CancellationToken>()))
            .ReturnsAsync(new IntegrationApiKeyAuthenticationResult(IntegrationApiKeyAuthenticationStatus.Accepted, "catalog-application"));
        var context = new DefaultHttpContext();
        context.Request.Scheme = "https";
        context.Request.Headers[IntegrationApiKeyTransport.HeaderName] = "synthetic";
        var options = new Mock<IOptionsMonitor<AuthenticationSchemeOptions>>();
        options.Setup(item => item.Get(It.IsAny<string>())).Returns(new AuthenticationSchemeOptions());
        var handler = new IntegrationApiKeyAuthenticationHandler(
            options.Object, NullLoggerFactory.Instance, UrlEncoder.Default, new IntegrationApiKeyTransport([]), keys.Object);
        var scheme = new AuthenticationScheme(IntegrationApiKeyAccess.AuthenticationScheme, null, typeof(IntegrationApiKeyAuthenticationHandler));
        await handler.InitializeAsync(scheme, context);

        var result = await handler.AuthenticateAsync();

        Assert.True(result.Succeeded);
        Assert.Equal("catalog-application", result.Principal!.FindFirst(IntegrationApiKeyAccess.ApplicationClaim)?.Value);
        Assert.Equal(IntegrationApiKeyAccess.WikiCatalogScope, result.Principal.FindFirst(IntegrationApiKeyAccess.AuthenticationClaim)?.Value);
        Assert.Null(result.Principal.FindFirst("sub"));
        Assert.Null(result.Principal.FindFirst(ClaimTypes.NameIdentifier));
        Assert.Null(result.Principal.FindFirst(ClaimTypes.Role));
    }

    [Fact]
    public async Task ApplicationEligibility_ShouldFollowCurrentOpenIddictState()
    {
        var token = TestContext.Current.CancellationToken;
        await using var connection = new SqliteConnection("Data Source=:memory:");
        await connection.OpenAsync(token);
        await using var db = new AuthOpenIddictDbContext(new DbContextOptionsBuilder<AuthOpenIddictDbContext>()
            .UseSqlite(connection).Options);
        await db.Database.EnsureCreatedAsync(token);
        var app = new OpenIddictEntityFrameworkCoreApplication
        {
            Id = "integration-test", ClientId = "wiki-catalog-sync",
            ClientType = "confidential", Permissions = "[\"gt:client_credentials\"]", Properties = "{\"IsDeleted\":\"false\"}"
        };
        db.Add(app);
        await db.SaveChangesAsync(token);
        var directory = new IntegrationApplicationDirectory(db);
        Assert.True(await directory.IsEligibleAsync(app.Id, token));
        app.Properties = "{\"status\":\"Disabled\"}";
        await db.SaveChangesAsync(token);
        Assert.False(await directory.IsEligibleAsync(app.Id, token));
        app.Properties = "{ \"IsDeleted\": true }";
        await db.SaveChangesAsync(token);
        Assert.False(await directory.IsEligibleAsync(app.Id, token));
        app.Properties = null;
        app.Permissions = "[\"gt:authorization_code\"]";
        await db.SaveChangesAsync(token);
        Assert.False(await directory.IsEligibleAsync(app.Id, token));
    }

    [Fact]
    public async Task CredentialEndpoint_ShouldPreserveAuditMetadataWithoutRecordingBodies()
    {
        const string secret = "synthetic-one-time-api-key";
        var audit = new Mock<IBaseService<AuditLog, AuditLogVo>>();
        AuditLog? recorded = null;
        audit.Setup(item => item.AddSplitAsync(It.IsAny<AuditLog>()))
            .Callback<AuditLog>(item => recorded = item)
            .ReturnsAsync(new List<long>());
        var current = new Mock<ICurrentUserAccessor>();
        current.SetupGet(item => item.Current).Returns(new CurrentUser { UserId = 15 });
        await using var provider = new ServiceCollection().AddSingleton(current.Object).AddSingleton(audit.Object).BuildServiceProvider();
        var context = new DefaultHttpContext { RequestServices = provider };
        context.Request.Path = "/api/v1/IntegrationApiKey/Issue/application";
        context.Request.Method = HttpMethods.Post;
        context.Request.ContentType = "application/json";
        using var request = new MemoryStream(Encoding.UTF8.GetBytes("{\"reason\":\"test\"}"));
        using var response = new MemoryStream();
        context.Request.Body = request;
        context.Request.ContentLength = request.Length;
        context.Response.Body = response;
        context.SetEndpoint(new Endpoint(_ => Task.CompletedTask,
            new EndpointMetadataCollection(new SuppressAuditPayloadAttribute()), "issue integration api key"));
        var middleware = new AuditLogMiddleware(async http =>
        {
            http.Response.ContentType = "application/json";
            await http.Response.WriteAsync("{\"voSecret\":\"" + secret + "\"}");
        }, new AuditLogOptions { LogResponseBody = true, EnableLogging = false });

        await middleware.InvokeAsync(context, provider);

        Assert.NotNull(recorded);
        Assert.Equal(15, recorded.UserId);
        Assert.Equal(200, recorded.ResponseStatusCode);
        Assert.Null(recorded.RequestBody);
        Assert.Null(recorded.ResponseBody);
        Assert.Contains(secret, Encoding.UTF8.GetString(response.ToArray()));
    }
}
