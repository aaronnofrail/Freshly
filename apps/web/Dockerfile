FROM ghcr.io/cirruslabs/flutter:3.32.0 AS mobile-preview

WORKDIR /workspace/apps/mobile
COPY apps/mobile/ ./
RUN flutter pub get && bash tool/build_web_preview.sh

FROM node:24-alpine AS build

WORKDIR /app
COPY apps/web/package.json apps/web/pnpm-lock.yaml ./
RUN corepack enable && corepack prepare pnpm@10.20.0 --activate && pnpm install --frozen-lockfile
COPY apps/web/ .
COPY --from=mobile-preview /workspace/apps/web/public/mobile-preview ./public/mobile-preview
RUN pnpm build

FROM node:24-alpine AS runtime
WORKDIR /app
ENV NODE_ENV=production
COPY --from=build /app/.next/standalone ./
COPY --from=build /app/.next/static ./.next/static
COPY --from=build /app/public ./public
EXPOSE 3000
CMD ["node", "server.js"]
