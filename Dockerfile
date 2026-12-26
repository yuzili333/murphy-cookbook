FROM node:24-bookworm-slim AS build
WORKDIR /app
RUN npm install --global pnpm@10.26.0
COPY package.json pnpm-workspace.yaml pnpm-lock.yaml ./
COPY apps/server/package.json apps/server/
RUN pnpm install --frozen-lockfile --ignore-scripts
COPY apps/server/ apps/server/
RUN pnpm build:server && CI=true pnpm install --prod --frozen-lockfile --offline --ignore-scripts

FROM node:24-bookworm-slim
WORKDIR /app/apps/server
ENV NODE_ENV=production PORT=3001
COPY --from=build /app/node_modules /app/node_modules
COPY --from=build /app/apps/server/node_modules ./node_modules
COPY --from=build /app/apps/server/package.json ./
COPY --from=build /app/apps/server/dist ./dist
USER node
HEALTHCHECK --interval=10s --timeout=4s --start-period=15s --retries=3 CMD node -e "fetch('http://127.0.0.1:3001/health').then(r=>process.exit(r.ok?0:1))"
CMD ["node","dist/index.js"]
