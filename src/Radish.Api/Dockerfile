# Build on each target architecture; Debian 12 fixes the native glibc floor.
FROM node:24-bookworm-slim AS native-node
FROM rust:1.96.0-bookworm AS native
COPY --from=native-node /usr/local/bin/node /usr/local/bin/node
WORKDIR /src
COPY Lib/radish.lib Lib/radish.lib
COPY LICENSE LICENSE
COPY scripts/build-native-images.mjs scripts/build-native-images.mjs
COPY clients/radish.flutter/assets/fonts/noto clients/radish.flutter/assets/fonts/noto
RUN node scripts/build-native-images.mjs

FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build
COPY --from=native-node /usr/local/bin/node /usr/local/bin/node
ARG BUILD_CONFIGURATION=Release
WORKDIR /src
COPY . .
COPY --from=native /src/artifacts/native /src/artifacts/native
RUN dotnet restore "./src/Radish.Api/Radish.Api.csproj"
RUN dotnet publish "./src/Radish.Api/Radish.Api.csproj" -c $BUILD_CONFIGURATION -o /app/publish /p:UseAppHost=false /p:ErrorOnDuplicatePublishOutputFiles=false \
    && cp /src/src/Radish.Api/appsettings.json /app/publish/appsettings.json

FROM mcr.microsoft.com/dotnet/aspnet:10.0 AS final
# CVE-2026-109518: disable download retries until APT itself is patched.
RUN apt-get update -o Acquire::Retries=0 \
    && apt-get install -o Acquire::Retries=0 -y --no-install-recommends --only-upgrade apt libapt-pkg6.0t64 \
    && dpkg --compare-versions "$(dpkg-query -W -f='${Version}' apt)" ge 2.8.4ubuntu0.1 \
    && dpkg --compare-versions "$(dpkg-query -W -f='${Version}' libapt-pkg6.0t64)" ge 2.8.4ubuntu0.1 \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /app
EXPOSE 5100
COPY --from=build /app/publish .
COPY --from=build /src/docs ./docs
COPY --from=build /src/assets/defaults ./assets/defaults
RUN mkdir -p /app/DataBases/Uploads /app/Logs
ENTRYPOINT ["dotnet", "Radish.Api.dll"]
