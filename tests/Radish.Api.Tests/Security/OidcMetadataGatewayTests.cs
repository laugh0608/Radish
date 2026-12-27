using System;
using System.IO;
using System.Linq;
using System.Net;
using System.Net.Http;
using System.Text.Json;
using System.Threading;
using System.Threading.Tasks;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.DataProtection;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using Microsoft.Extensions.Options;
using OpenIddict.Server;
using Radish.Api.Tests.ErrorHandling;
using Radish.Auth.OpenIddict;
using Radish.Gateway;
using Xunit;
using Yarp.ReverseProxy.Configuration;
using Yarp.ReverseProxy.Forwarder;
using Yarp.ReverseProxy.Health;
using Yarp.ReverseProxy.Model;

namespace Radish.Api.Tests.Security;

public sealed class OidcMetadataGatewayTests
{
    private const string Discovery = "/.well-known/openid-configuration";
    private const string Jwks = "/.well-known/jwks";

    [Fact]
    public async Task ShippedConfiguration_ShouldExposeOnlyTwoExactMetadataRoutesForGet()
    {
        using var upstream = new InMemoryUpstream();
        await using var gateway = CreateGateway(upstream);
        var routes = gateway.Services.GetServices<IProxyConfigProvider>()
            .SelectMany(provider => provider.GetConfig().Routes)
            .Where(route => route.ClusterId == "authCluster" &&
                            route.Match.Path?.StartsWith("/.well-known/", StringComparison.OrdinalIgnoreCase) == true)
            .ToDictionary(route => route.RouteId);
        Assert.Equal(2, routes.Count);
        Assert.Equal(Discovery, routes["auth-oidc-discovery"].Match.Path);
        Assert.Equal(Jwks, routes["auth-oidc-jwks"].Match.Path);
        Assert.All(routes.Values, route => Assert.Equal("GET", Assert.Single(route.Match.Methods!)));

        using var auth = new ConfigurationManager();
        auth.AddJsonFile(SettingsPath("Radish.Auth"), optional: false, reloadOnChange: false);
        Assert.Equal(gateway.Configuration["GatewayService:PublicUrl"], auth["OpenIddict:Server:Issuer"]);
    }

    [Theory]
    [InlineData("https://localhost:5000", false)]
    [InlineData("https://login.radish.test:8443", true)]
    [InlineData("https://login.radish.test", true)]
    public async Task Discovery_ShouldLeadToOpenIddictSigningKey(string origin, bool behindProxy)
    {
        await using var auth = CreateAuth(origin);
        using var upstream = CreateAuthUpstream(auth);
        await using var gateway = CreateGateway(upstream, behindProxy ? origin + "/" : null);
        var discovery = await SendAsync(gateway, new Uri(origin + Discovery), forwarded: behindProxy);
        AssertForwarded(upstream.LastRequest!, Discovery, new Uri(origin).Authority);
        using var document = ReadJson(discovery);
        var metadata = document.RootElement;
        Assert.Equal(origin + "/", metadata.GetProperty("issuer").GetString());
        Assert.Equal(origin + "/connect/authorize", metadata.GetProperty("authorization_endpoint").GetString());
        Assert.Equal(origin + "/connect/token", metadata.GetProperty("token_endpoint").GetString());
        Assert.Equal(origin + "/connect/endsession", metadata.GetProperty("end_session_endpoint").GetString());
        var keyUri = metadata.GetProperty("jwks_uri").GetString();
        Assert.NotNull(keyUri);
        Assert.Equal(origin + Jwks, keyUri);

        var keys = await SendAsync(gateway, new Uri(keyUri), forwarded: behindProxy);
        AssertForwarded(upstream.LastRequest!, Jwks, new Uri(origin).Authority);
        using var jwks = ReadJson(keys);
        var key = Assert.Single(jwks.RootElement.GetProperty("keys").EnumerateArray());
        var signing = Assert.Single(auth.GetRequiredService<IOptions<OpenIddictServerOptions>>().Value.SigningCredentials);
        Assert.False(string.IsNullOrEmpty(signing.Kid));
        Assert.Equal(signing.Kid, key.GetProperty("kid").GetString());
        Assert.Equal("sig", key.GetProperty("use").GetString());
        Assert.False(key.TryGetProperty("d", out _));
    }

    [Theory]
    [InlineData(Discovery, "POST", 405)]
    [InlineData(Jwks, "HEAD", 405)]
    [InlineData(Discovery, "OPTIONS", 405)]
    [InlineData(Jwks, "PUT", 405)]
    [InlineData(Discovery + "/", "GET", 404)]
    [InlineData("/.well-known/JWKS", "GET", 404)]
    public async Task InvalidMethodOrSpelling_ShouldNotReachAuthOrFrontend(string path, string method, int status)
    {
        using var upstream = new InMemoryUpstream();
        await using var gateway = CreateGateway(upstream);
        var response = await SendAsync(gateway, new Uri("https://localhost:5000" + path), method);
        Assert.Equal(status, response.StatusCode);
        if (status == 405) Assert.Equal("GET", response.Headers.Allow.ToString());
        Assert.Null(upstream.LastRequest);
    }

    [Theory]
    [InlineData("https://foreign.test", null, false, 400)]
    [InlineData("https://foreign.test:5000", null, true, 400)]
    [InlineData("https://localhost:5200", null, true, 400)]
    [InlineData("http://localhost:5000", null, false, 400)]
    [InlineData("https://localhost:5000", "http://localhost:5000", false, 503)]
    [InlineData("https://localhost:5000", "https://localhost:5000/prefix", true, 503)]
    [InlineData("https://localhost:5000", "https://localhost:5000/path/..", true, 503)]
    public async Task InvalidOrigin_ShouldFailClosed(string target, string? configured, bool forwarded, int status)
    {
        using var upstream = new InMemoryUpstream();
        await using var gateway = CreateGateway(upstream, configured);
        foreach (var path in new[] { Discovery, Jwks })
        {
            var response = await SendAsync(gateway, new Uri(target + path), forwarded: forwarded);
            Assert.Equal(status, response.StatusCode);
            Assert.Null(upstream.LastRequest);
        }
    }

    [Theory]
    [InlineData(Discovery)]
    [InlineData(Jwks)]
    public async Task AuthFailure_ShouldNotReturnFrontendContent(string path)
    {
        using var upstream = new InMemoryUpstream((_, _) => throw new HttpRequestException("Auth unavailable"));
        await using var gateway = CreateGateway(upstream);
        var response = await SendAsync(gateway, new Uri("https://localhost:5000" + path));
        Assert.Equal(502, response.StatusCode);
        AssertForwarded(upstream.LastRequest!, path, "localhost:5000");
    }

    [Theory]
    [InlineData("/.well-known/oauth-authorization-server", 3000)]
    [InlineData("/.well-known/other", 3000)]
    [InlineData(Jwks + "/extra", 3000)]
    [InlineData("/connect/radish-instance", 5200)]
    [InlineData("/connect/authorize", 5200)]
    [InlineData("/web/session/callback", 5200)]
    [InlineData("/Account/Login", 5200)]
    public async Task OtherPaths_ShouldKeepExistingDestination(string path, int port)
    {
        using var upstream = new InMemoryUpstream();
        await using var gateway = CreateGateway(upstream, "invalid");
        var response = await SendAsync(gateway, new Uri("https://localhost:5000" + path));
        Assert.Equal(200, response.StatusCode);
        Assert.Equal(new Uri($"http://localhost:{port}{path}"), upstream.LastRequest?.RequestUri);
    }

    private static void AssertForwarded(HttpRequestMessage request, string path, string authority)
    {
        Assert.Equal(new Uri("http://localhost:5200" + path), request.RequestUri);
        Assert.Equal(HttpMethod.Get, request.Method);
        Assert.Equal(authority, Assert.Single(request.Headers.GetValues("X-Forwarded-Host")));
        Assert.Equal("https", Assert.Single(request.Headers.GetValues("X-Forwarded-Proto")));
        Assert.False(request.Headers.Contains("Cookie"));
        Assert.False(request.Headers.Contains("Authorization"));
        Assert.False(request.Headers.Contains("X-Forwarded-Prefix"));
    }

    private static JsonDocument ReadJson(HttpResponse response)
    {
        Assert.Equal(200, response.StatusCode);
        Assert.StartsWith("application/json", response.ContentType);
        return JsonDocument.Parse(((MemoryStream)response.Body).ToArray());
    }

    // 只构造中间件管线。OpenIddict 使用临时密钥，两个管线都不启动服务器。
    private static ServiceProvider CreateAuth(string origin)
    {
        var services = new ServiceCollection();
        services.AddLogging();
        services.AddAuthentication();
        services.Configure<ForwardedHeadersOptions>(AuthForwardedHeadersPolicy.Configure);
        services.AddOpenIddict()
            .AddCore(options => options.UseEntityFrameworkCore().UseDbContext<AuthOpenIddictDbContext>())
            .AddServer(options =>
            {
                options.SetIssuer(new Uri(origin));
                options.SetAuthorizationEndpointUris("/connect/authorize")
                    .SetTokenEndpointUris("/connect/token")
                    .SetEndSessionEndpointUris("/connect/endsession");
                options.AllowAuthorizationCodeFlow();
                options.AddEphemeralSigningKey().AddEphemeralEncryptionKey();
                options.UseAspNetCore().EnableAuthorizationEndpointPassthrough().EnableEndSessionEndpointPassthrough();
            });
        return services.BuildServiceProvider();
    }

    private static InMemoryUpstream CreateAuthUpstream(ServiceProvider auth)
    {
        var pipeline = new ApplicationBuilder(auth).UseForwardedHeaders().UseAuthentication().Build();
        return new InMemoryUpstream(async (request, _) =>
        {
            await using var scope = auth.CreateAsyncScope();
            var context = new DefaultHttpContext { RequestServices = scope.ServiceProvider };
            var uri = request.RequestUri!;
            context.Request.Method = request.Method.Method;
            context.Request.Scheme = uri.Scheme;
            context.Request.Host = HostString.FromUriComponent(uri);
            context.Request.Path = uri.AbsolutePath;
            foreach (var header in request.Headers)
            {
                context.Request.Headers[header.Key] = header.Value.ToArray();
            }
            await using var body = new MemoryStream();
            context.Response.Body = body;
            await pipeline(context);
            var response = new HttpResponseMessage((HttpStatusCode)context.Response.StatusCode)
            {
                Content = new ByteArrayContent(body.ToArray())
            };
            response.Content.Headers.TryAddWithoutValidation("Content-Type", context.Response.ContentType);
            return response;
        });
    }

    private static string SettingsPath(string host)
    {
        var directory = new DirectoryInfo(AppContext.BaseDirectory);
        while (directory != null && !File.Exists(Path.Combine(directory.FullName, "Radish.slnx")))
        {
            directory = directory.Parent;
        }
        Assert.NotNull(directory);
        return Path.Combine(directory.FullName, "src", host, "appsettings.json");
    }

    private static WebApplication CreateGateway(InMemoryUpstream upstream, string? configured = null)
    {
        var builder = WebApplication.CreateEmptyBuilder(new WebApplicationOptions());
        builder.WebHost.UseKestrel();
        builder.Configuration.AddJsonFile(SettingsPath("Radish.Gateway"), optional: false, reloadOnChange: false);
        builder.Configuration.AddInMemoryCollection();
        builder.Configuration["RADISH_PUBLIC_URL"] = configured;
        builder.Services.AddMetrics();
        builder.Services.AddRouting();
        builder.Services.AddSingleton<IActiveHealthCheckMonitor>(new YarpConfigurationTestSupport.NoProbeMonitor());
        builder.Services.AddReverseProxy().LoadFromConfig(builder.Configuration.GetSection("ReverseProxy")).AddWebSessionRouting();
        builder.Services.RemoveAll<IClusterChangeListener>();
        builder.Services.RemoveAll<IDataProtectionProvider>();
        builder.Services.AddSingleton<IDataProtectionProvider>(new EphemeralDataProtectionProvider());
        builder.Services.RemoveAll<IForwarderHttpClientFactory>();
        builder.Services.AddSingleton<IForwarderHttpClientFactory>(upstream);
        var app = builder.Build();
        var forwarded = new ForwardedHeadersOptions();
        AuthForwardedHeadersPolicy.Configure(forwarded);
        app.UseForwardedHeaders(forwarded);
        app.UseOidcMetadataPolicy(app.Configuration);
        app.UseRouting();
        app.MapReverseProxy();
        app.UseEndpoints(_ => { });
        return app;
    }

    private static async Task<HttpResponse> SendAsync(WebApplication app, Uri target, string method = "GET", bool forwarded = false)
    {
        var pipeline = ((IApplicationBuilder)app).Build();
        await using var scope = app.Services.CreateAsyncScope();
        var context = new DefaultHttpContext { RequestServices = scope.ServiceProvider };
        context.Request.Method = method;
        context.Request.Scheme = forwarded ? "http" : target.Scheme;
        context.Request.Host = forwarded ? new HostString("internal-gateway", 5000) : HostString.FromUriComponent(target);
        context.Request.Path = target.AbsolutePath;
        context.Request.Headers.Cookie = "example=private";
        context.Request.Headers.Authorization = "Bearer private";
        context.Request.Headers["X-Forwarded-Prefix"] = "/spoof";
        if (forwarded)
        {
            context.Request.Headers["X-Forwarded-Host"] = "spoof.invalid, " + target.Authority;
            context.Request.Headers["X-Forwarded-Proto"] = "http, " + target.Scheme;
        }
        context.Response.Body = new MemoryStream();
        await pipeline(context);
        return context.Response;
    }

    private sealed class InMemoryUpstream(
        Func<HttpRequestMessage, CancellationToken, Task<HttpResponseMessage>>? send = null)
        : HttpMessageHandler, IForwarderHttpClientFactory
    {
        public HttpRequestMessage? LastRequest { get; private set; }
        public HttpMessageInvoker CreateClient(ForwarderHttpClientContext context) => new(this, disposeHandler: false);

        protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
        {
            LastRequest = request;
            return send?.Invoke(request, cancellationToken) ?? Task.FromResult(new HttpResponseMessage(HttpStatusCode.OK));
        }
    }
}
