FROM node:24-bookworm-slim AS build
WORKDIR /src

COPY package.json package-lock.json ./
COPY frontend/radish.client/package.json frontend/radish.client/package.json
COPY frontend/radish.console/package.json frontend/radish.console/package.json
COPY frontend/radish.http/package.json frontend/radish.http/package.json
COPY frontend/radish.ui/package.json frontend/radish.ui/package.json

RUN npm ci

COPY frontend ./frontend

RUN npm run build --workspace=radish.client
RUN npm run build --workspace=radish.console

FROM node:24-alpine3.25 AS final
WORKDIR /app
ENV NODE_ENV=production

# CVE-2026-124747 的修复下限适用于 Alpine 3.25，切换分支时需复核。
RUN apk add --no-cache \
    'busybox>=1.38.0-r12' \
    'busybox-binsh>=1.38.0-r12' \
    'ssl_client>=1.38.0-r12'

RUN rm -rf \
    /opt/yarn* \
    /usr/local/bin/corepack \
    /usr/local/bin/npm \
    /usr/local/bin/npx \
    /usr/local/lib/node_modules/corepack \
    /usr/local/lib/node_modules/npm

COPY --from=build /src/frontend/radish.client/dist ./client
COPY --from=build /src/frontend/radish.console/dist ./console
COPY --from=build /src/frontend/scripts/serve-static.mjs ./frontend/scripts/serve-static.mjs
COPY --from=build /src/frontend/scripts/logging ./frontend/scripts/logging
COPY src/Radish.Common/LogTool/Contracts/runtime-log-policy.v1.json ./src/Radish.Common/LogTool/Contracts/runtime-log-policy.v1.json

EXPOSE 80
CMD ["node", "/app/frontend/scripts/serve-static.mjs"]
