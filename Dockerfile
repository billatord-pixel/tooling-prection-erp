FROM node:22-bookworm-slim AS base
RUN apt-get update && apt-get install -y --no-install-recommends openssl ca-certificates && apt-get clean

FROM base AS build
WORKDIR /app
ENV NEXT_TELEMETRY_DISABLED=1 NEXT_BUILD_DIR=.next TP_STANDALONE=1
ADD tooling-prection-source.tar.gz /app/
RUN corepack enable && pnpm install --frozen-lockfile && pnpm db:generate && pnpm build
# Reuse the build store to retain dynamic imports without shipping development tools.
RUN mkdir /prod && cp package.json pnpm-lock.yaml pnpm-workspace.yaml /prod/ && cd /prod && pnpm install --offline --prod --ignore-scripts --frozen-lockfile
RUN set -eu; src="$(readlink -f node_modules/@prisma/client)/../../.prisma"; dst="$(readlink -f /prod/node_modules/@prisma/client)/../../.prisma"; cp -a "$src" "$dst"

FROM base
WORKDIR /app
ENV NODE_ENV=production NEXT_TELEMETRY_DISABLED=1 PORT=3000 HOSTNAME=0.0.0.0
COPY --from=build /prod/node_modules ./node_modules
COPY --from=build /app/.next/standalone/.next ./.next
COPY --from=build /app/.next/standalone/server.js /app/package.json ./
COPY --from=build /app/.next/static ./.next/static
COPY --from=build /app/public ./public
RUN node --input-type=module -e "import PDFDocument from 'pdfkit'; const doc=new PDFDocument();doc.font('Helvetica-Bold').text('Tooling Prection');doc.end()"
RUN node -e "new (require('@prisma/client').PrismaClient)(); require.resolve('pdfjs-dist/legacy/build/pdf.worker.mjs')" && test -s public/fonts/ToolingUnicode-Regular.ttf
EXPOSE 3000
CMD ["node","server.js"]
