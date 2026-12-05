FROM node:24.23.0-bookworm-slim AS build
RUN corepack enable
WORKDIR /workspace
COPY package.json pnpm-lock.yaml pnpm-workspace.yaml tsconfig.base.json ./
COPY apps/api ./apps/api
COPY apps/mcp ./apps/mcp
COPY apps/worker ./apps/worker
COPY packages ./packages
RUN pnpm install --frozen-lockfile
RUN pnpm build && CI=true pnpm install --prod --offline --frozen-lockfile --ignore-scripts

FROM node:24.23.0-bookworm-slim AS runtime
ARG APP
ENV APP=${APP}
ENV NODE_ENV=production
RUN corepack enable && groupadd --system healthos && useradd --system --gid healthos healthos
WORKDIR /workspace
COPY --from=build --chown=healthos:healthos /workspace /workspace
USER healthos
CMD ["sh", "-c", "node apps/${APP}/dist/server.js"]

