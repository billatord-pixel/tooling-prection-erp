FROM node:22-bookworm-slim AS base
RUN apt-get update && apt-get install -y --no-install-recommends openssl ca-certificates && apt-get clean

FROM base AS build
WORKDIR /app
ENV NEXT_TELEMETRY_DISABLED=1 NEXT_BUILD_DIR=.next TP_STANDALONE=1
ADD tooling-prection-source.tar.gz /app/
RUN corepack enable && pnpm install --frozen-lockfile && pnpm db:generate && pnpm build
# Keep dynamic PDFKit imports (standard fonts) together with their package exports.
RUN set -eu; pkg="$(readlink -f node_modules/pdfkit)"; dest=".next/standalone/${pkg#/app/}"; mkdir -p "$dest"; cp -a "$pkg/." "$dest/"; cd .next/standalone/node_modules; if [ -e pdfkit ] || [ -L pdfkit ]; then mv pdfkit pdfkit-traced; fi; ln -s "${pkg#/app/node_modules/}" pdfkit

FROM base
WORKDIR /app
ENV NODE_ENV=production NEXT_TELEMETRY_DISABLED=1 PORT=3000 HOSTNAME=0.0.0.0
COPY --from=build /app/.next/standalone ./
COPY --from=build /app/.next/static ./.next/static
COPY --from=build /app/public ./public
RUN node --input-type=module -e "import PDFDocument from 'pdfkit'; const doc=new PDFDocument();doc.font('Helvetica-Bold').text('Tooling Prection');doc.end()"
RUN node -e "new (require('@prisma/client').PrismaClient)(); require.resolve('pdfjs-dist/legacy/build/pdf.worker.mjs')" && test -s public/fonts/ToolingUnicode-Regular.ttf
EXPOSE 3000
CMD ["node","server.js"]
