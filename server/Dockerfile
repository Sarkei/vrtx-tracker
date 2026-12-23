# VRTX Tracker Backend: Multi-Stage-Build nach dem Baukastenstandard.
# Builder: npm ci, TypeScript-Prüfung, esbuild-Bundle.
# Runtime: nur Produktabhängigkeiten und das gebündelte server.js.
FROM node:20-alpine AS builder
WORKDIR /bau
COPY package.json package-lock.json* ./
RUN npm ci
COPY tsconfig.json ./
COPY src ./src
RUN npx tsc --noEmit && npx esbuild src/server.ts --bundle --packages=external --platform=node --format=esm --outfile=dist/server.js

FROM node:20-alpine
ENV NODE_ENV=production
WORKDIR /app
COPY package.json package-lock.json* ./
RUN npm ci --omit=dev && rm -rf /root/.npm
COPY --from=builder /bau/dist/server.js ./server.js
EXPOSE 3000
USER node
CMD ["node", "server.js"]
