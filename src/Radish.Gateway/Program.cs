using Microsoft.Extensions.DependencyInjection.Extensions;
using Microsoft.Extensions.FileProviders;
using Microsoft.AspNetCore.Diagnostics.HealthChecks;
using Microsoft.AspNetCore.HttpOverrides;
using Microsoft.Extensions.Diagnostics.HealthChecks;
using Radish.Common;
using Radish.Common.CoreTool;
using Radish.Common.HealthTool;
using Radish.Common.HttpContextTool;
using Radish.Gateway;
using Radish.Gateway.PublicHead;
using Radish.Gateway.HealthChecks;
using Radish.Extension.Log;
using Serilog;
using Yarp.ReverseProxy;

return await RuntimeProcess.RunAsync("gateway", async () =>
{
    var builder = WebApplication.CreateBuilder(args);

    static string ResolveSharedConfigPath(string basePath, string contentRootPath)
    {
        var candidates = new[]
        {
            Path.Combine(basePath, "appsettings.Shared.json"),
            Path.Combine(contentRootPath, "appsettings.Shared.json")
        };

        foreach (var candidate in candidates)
        {
            if (File.Exists(candidate))
            {
                return candidate;
            }
        }

        var currentDir = new DirectoryInfo(contentRootPath);
        while (currentDir != null)
        {
            var candidate = Path.Combine(currentDir.FullName, "appsettings.Shared.json");
            if (File.Exists(candidate))
            {
                return candidate;
            }

            currentDir = currentDir.Parent;
        }

        return Path.Combine(contentRootPath, "appsettings.Shared.json");
    }

    static void RemoveHttpSysDelegationRegistrations(IServiceCollection services)
    {
        for (var index = services.Count - 1; index >= 0; index--)
        {
            var descriptor = services[index];
            var serviceTypeName = descriptor.ServiceType.FullName ?? string.Empty;
            var implementationTypeName = descriptor.ImplementationType?.FullName ?? string.Empty;
            var implementationFactoryMethodName = descriptor.ImplementationFactory?.Method.Name ?? string.Empty;
            var implementationFactoryReturnTypeName = descriptor.ImplementationFactory?.Method.ReturnType.FullName ?? string.Empty;

            if (serviceTypeName.Contains("Yarp.ReverseProxy.Delegation", StringComparison.Ordinal) ||
                implementationTypeName.Contains("Yarp.ReverseProxy.Delegation", StringComparison.Ordinal) ||
                implementationFactoryMethodName.Contains("HttpSysDelegation", StringComparison.Ordinal) ||
                implementationFactoryReturnTypeName.Contains("Yarp.ReverseProxy.Delegation", StringComparison.Ordinal))
            {
                services.RemoveAt(index);
            }
        }
    }

    // ===== 配置管理 =====
    var basePath = AppContext.BaseDirectory;
    var sharedConfigPath = ResolveSharedConfigPath(basePath, builder.Environment.ContentRootPath);
    builder.Configuration.Sources.Clear();
    builder.Configuration.AddJsonFile(sharedConfigPath, optional: true, reloadOnChange: false);
    builder.Configuration.AddJsonFile("appsettings.json", optional: true, reloadOnChange: false);
    builder.Configuration.AddJsonFile("appsettings.Local.json", optional: true, reloadOnChange: false);
    builder.Configuration.AddEnvironmentVariables();
    builder.Configuration.ConfigureApplication();

    // 绑定 InternalApp 扩展中的环境变量
    builder.ConfigureApplication();
    using var runtimeLogging = new RuntimeLoggingSession(builder.Configuration, builder.Environment.EnvironmentName, "gateway");

    // ===== Razor Pages 配置 =====
    builder.Services.AddRazorPages();

    // ===== CORS 配置 =====
    var allowedOrigins = CorsOriginResolver.ResolveAllowedOrigins(builder.Configuration);

    builder.Services.AddCors(options =>
    {
        options.AddPolicy("GatewayCorsPolicy", policyBuilder =>
        {
            policyBuilder
                .WithOrigins(allowedOrigins)
                .AllowAnyMethod()
                .AllowAnyHeader()
                .AllowCredentials();
        });
    });

    builder.Services.Configure<ForwardedHeadersOptions>(options =>
    {
        options.ForwardedHeaders = ForwardedHeaders.XForwardedFor |
                                   ForwardedHeaders.XForwardedProto |
                                   ForwardedHeaders.XForwardedHost;

        options.KnownIPNetworks.Clear();
        options.KnownProxies.Clear();
    });

    // ===== 健康检查配置 =====
    var healthCheckTags = GatewayHostHealthChecks.CreateTags(builder.Configuration);
    builder.Services.AddGatewayHostHealthChecks(builder.Configuration, healthCheckTags);

    // ===== AppSettings 工具初始化 =====
    builder.Services.AddSingleton(new AppSettingsTool(builder.Configuration));
    builder.Services.AddMemoryCache();
    builder.Services.AddHttpClient<PublicHeadSnapshotClient>(client =>
    {
        client.Timeout = TimeSpan.FromSeconds(3);
    });

    // ===== Serilog 日志配置 =====
    builder.Host.AddSerilogSetup(runtimeLogging);

    // ===== YARP 反向代理配置 =====
    builder.Services.AddReverseProxy()
        .LoadFromConfig(builder.Configuration.GetSection("ReverseProxy"))
        .AddWebSessionRouting();

    var delegationRemoved = !OperatingSystem.IsWindows();
    if (delegationRemoved)
    {
        RemoveHttpSysDelegationRegistrations(builder.Services);
    }

    var app = builder.Build();
    runtimeLogging.AttachGatewayLifetime(app.Lifetime, Log.Logger);

    var enableHttpsRedirection = app.Configuration.GetValue<bool?>("GatewayRuntime:EnableHttpsRedirection") ??
        app.Environment.IsDevelopment();

    // 绑定 InternalApp 扩展中的服务
    app.ConfigureApplication();

    // ===== 中间件配置 =====
    var integrationTransport = new IntegrationApiKeyTransport(
        app.Configuration.GetSection("IntegrationApiKeys:TrustedIngressNetworks").Get<string[]>() ?? []);
    app.Use(async (context, next) =>
    {
        if (Radish.Common.LogTool.RuntimeLogIngestScope.IsInternalPath(context.Request.Path.Value ?? ""))
        {
            context.Response.StatusCode = StatusCodes.Status404NotFound;
            return;
        }
        if (!integrationTransport.IsSecure(context) && IntegrationApiKeyTransport.RequiresSecureIngress(context.Request))
        {
            context.Response.StatusCode = StatusCodes.Status400BadRequest;
            return;
        }
        await next(context);
    });
    app.UseForwardedHeaders();

    if (app.Environment.IsDevelopment())
    {
        app.UseDeveloperExceptionPage();
    }
    else
    {
        app.UseExceptionHandler("/Error");
        app.UseHsts();
    }

    if (enableHttpsRedirection)
    {
        app.UseHttpsRedirection();
    }

    app.UseOidcMetadataPolicy(app.Configuration);
    app.UseStaticFiles();

    // 启用 WebSocket 支持（用于 Vite HMR）
    app.UseWebSockets();

    app.UseCors("GatewayCorsPolicy");

    app.UsePublicHeadSnapshotHtml();

    app.UseRouting();

    // ===== YARP 端点映射 =====
    app.MapReverseProxy();

    // ===== 端点映射 =====
    app.MapRazorPages();

    // 健康检查端点
    app.MapHealthChecks("/health", new HealthCheckOptions
    {
        Predicate = GatewayHostHealthChecks.IsMinimal,
    });
    app.MapHealthChecks("/healthz", new HealthCheckOptions
    {
        ResponseWriter = (context, report) => StructuredHealthCheckResponseWriter.WriteJsonAsync(context, report, healthCheckTags),
    });

    // 默认路由到门户页
    app.MapFallbackToPage("/Index");

    var startupLog = HostStartupLog.Gateway(builder.Environment.EnvironmentName, allowedOrigins.Length,
        healthCheckTags.Count, enableHttpsRedirection, delegationRemoved);
    using var startupSummaryRegistration = startupLog.Register(app.Lifetime, app.Urls, Log.Logger);

    await app.RunAsync();
});
