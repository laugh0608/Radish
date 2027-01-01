using System;
using System.IO;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Threading.Tasks;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging.Abstractions;
using OpenIddict.Abstractions;
using OpenIddict.Server;
using Radish.Auth.Controllers;
using Radish.Auth.OpenIddict;
using Xunit;

namespace Radish.Api.Tests.Auth;

public sealed class NativeInstanceDiscoveryTest
{
    private const string Id = "25E7AC28-4A75-49D0-B6BA-757B8FE61AAD";
    private const string Issuer = "https://localhost:5443";

    [Fact]
    public async Task AnonymousGetMatchesFlutterContractAndIgnoresRequestHost()
    {
        var (status, body) = await RequestAsync(Id, Issuer, Issuer + "/");
        Assert.Equal(200, status);
        var fixture = File.ReadAllText(Path.Combine(RepositoryRoot(), "clients", "radish.flutter",
            "test", "fixtures", "native_instance_v1.json"));
        Assert.True(JsonNode.DeepEquals(JsonNode.Parse(fixture), JsonNode.Parse(body)), body);
    }

    [Fact]
    public async Task NormalizesDefaultPortAndDnsCase()
    {
        var (status, body) = await RequestAsync(Id, "https://Community.Radish.Test:443/", "https://community.radish.test");
        Assert.Equal(200, status);
        Assert.Equal("https://community.radish.test/", JsonNode.Parse(body)!["voIssuer"]!.GetValue<string>());
    }

    [Theory]
    [InlineData(Issuer)]
    [InlineData("https://Community.Radish.Test:443/")]
    public async Task DiscoveryMatchesTheIssuerAttachedByOpenIddict(string issuer)
    {
        var (status, body) = await RequestAsync(Id, issuer, null);
        Assert.Equal(200, status);
        var transaction = new OpenIddictServerTransaction
        {
            Logger = NullLogger.Instance,
            Options = new OpenIddictServerOptions { Issuer = new Uri(issuer) },
            BaseUri = new Uri("https://internal-auth:5200/"),
            Request = new OpenIddictRequest { ClientId = "radish-client" },
            Response = new OpenIddictResponse()
        };
        var context = new OpenIddictServerEvents.ApplyAuthorizationResponseContext(transaction)
        {
            RedirectUri = "radish://oidc/callback"
        };
        await new OpenIddictServerHandlers.Authentication.AttachIssuer().HandleAsync(context);
        Assert.Equal(JsonNode.Parse(body)!["voIssuer"]!.GetValue<string>(), context.Response.Iss);
    }

    [Theory]
    [InlineData(null, Issuer, null, 404)]
    [InlineData(" ", Issuer, null, 404)]
    [InlineData("invalid", Issuer, null, 503)]
    [InlineData("00000000-0000-0000-0000-000000000000", Issuer, null, 503)]
    [InlineData(Id, null, Issuer, 503)]
    [InlineData(Id, Issuer, "https://other.radish.test", 503)]
    [InlineData(Id, Issuer, "https://localhost:5444", 503)]
    [InlineData(Id, "http://localhost:5443", null, 503)]
    [InlineData(Id, "https://user@localhost:5443", null, 503)]
    [InlineData(Id, "https://@localhost:5443", null, 503)]
    [InlineData(Id, Issuer, "https://user@localhost:5443", 503)]
    [InlineData(Id, "https://localhost:0", null, 503)]
    [InlineData(Id, "https://127.0.0.1:5443", null, 503)]
    [InlineData(Id, Issuer + "/prefix/..", null, 503)]
    [InlineData(Id, Issuer + "/?api=1", null, 503)]
    [InlineData(Id, Issuer + "#fragment", null, 503)]
    public async Task UnavailableDiscoveryDisclosesNoConfiguration(
        string? id, string? issuer, string? publicUrl, int expected)
    {
        var (status, body) = await RequestAsync(id, issuer, publicUrl);
        Assert.Equal(expected, status);
        Assert.Empty(body);
    }

    [Fact]
    public async Task DiscoveryIsReadOnlyAndDisabledInShippedConfiguration()
    {
        var (status, _) = await RequestAsync(Id, Issuer, null, "POST");
        Assert.Equal(405, status);
        var root = RepositoryRoot();
        var json = new JsonDocumentOptions { CommentHandling = JsonCommentHandling.Skip, AllowTrailingCommas = true };
        using var auth = JsonDocument.Parse(File.ReadAllText(Path.Combine(root, "src", "Radish.Auth", "appsettings.json")), json);
        Assert.Empty(auth.RootElement.GetProperty("NativeConnection").GetProperty("InstanceId").GetString()!);
        using var gateway = JsonDocument.Parse(File.ReadAllText(Path.Combine(root, "src", "Radish.Gateway", "appsettings.json")), json);
        var route = gateway.RootElement.GetProperty("ReverseProxy").GetProperty("Routes").GetProperty("auth-connect-route");
        Assert.Equal("authCluster", route.GetProperty("ClusterId").GetString());
        Assert.Equal("/connect/{**catch-all}", route.GetProperty("Match").GetProperty("Path").GetString());
    }

    private static string RepositoryRoot()
    {
        var directory = new DirectoryInfo(AppContext.BaseDirectory);
        while (directory != null && !File.Exists(Path.Combine(directory.FullName, "Radish.slnx")))
        {
            directory = directory.Parent;
        }
        return directory?.FullName ?? throw new DirectoryNotFoundException("Radish.slnx");
    }

    private static async Task<(int Status, string Body)> RequestAsync(
        string? id, string? issuer, string? publicUrl, string method = "GET")
    {
        var builder = WebApplication.CreateEmptyBuilder(new WebApplicationOptions
        {
            ApplicationName = typeof(NativeInstanceController).Assembly.GetName().Name
        });
        builder.WebHost.UseKestrel();
        builder.Services.AddMetrics();
        builder.Configuration.AddInMemoryCollection();
        builder.Configuration["NativeConnection:InstanceId"] = id;
        builder.Configuration["OpenIddict:Server:Issuer"] = issuer;
        builder.Configuration["RADISH_PUBLIC_URL"] = publicUrl;
        builder.Services.AddSingleton<INativeInstanceDiscoveryService>(
            new NativeInstanceDiscoveryService(builder.Configuration));
        builder.Services.AddControllers();
        builder.Services.AddAuthorization();
        await using var app = builder.Build();
        app.UseRouting();
        app.UseAuthorization();
        app.MapControllers();
        app.UseEndpoints(_ => { });
        var pipeline = ((IApplicationBuilder)app).Build();
        await using var scope = app.Services.CreateAsyncScope();
        var context = new DefaultHttpContext { RequestServices = scope.ServiceProvider };
        context.Request.Host = new HostString("internal-auth", 5200);
        context.Request.Headers["X-Forwarded-Host"] = "unexpected.radish.test";
        context.Request.Method = method;
        context.Request.Path = "/connect/radish-instance";
        await using var stream = new MemoryStream();
        context.Response.Body = stream;
        await pipeline(context);
        if (method == "GET")
        {
            Assert.NotNull(context.GetEndpoint()?.Metadata.GetMetadata<IAllowAnonymous>());
            Assert.Contains("no-store", context.Response.Headers.CacheControl.ToString());
            Assert.False(context.Response.Headers.ContainsKey("Set-Cookie"));
        }
        if (context.Response.StatusCode == 200)
        {
            Assert.StartsWith("application/json", context.Response.ContentType);
        }
        stream.Position = 0;
        using var reader = new StreamReader(stream);
        return (context.Response.StatusCode, await reader.ReadToEndAsync(TestContext.Current.CancellationToken));
    }
}
