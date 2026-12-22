FROM node:22-bookworm-slim AS build
WORKDIR /app
ENV NEXT_TELEMETRY_DISABLED=1 NEXT_BUILD_DIR=.next TP_STANDALONE=1
ADD tooling-prection-source.tar.gz /app/
RUN corepack enable && pnpm install --frozen-lockfile && pnpm db:generate && pnpm build

FROM node:22-bookworm-slim
WORKDIR /app
ENV NODE_ENV=production NEXT_TELEMETRY_DISABLED=1 PORT=3000 HOSTNAME=0.0.0.0
COPY --from=build /app/.next/standalone ./
COPY --from=build /app/.next/static ./.next/static
COPY --from=build /app/public ./public
RUN node -e "new (require('@prisma/client').PrismaClient)(); require.resolve('pdfjs-dist/legacy/build/pdf.worker.mjs')" && test -s public/fonts/ToolingUnicode-Regular.ttf
EXPOSE 3000
CMD ["node","server.js"]
