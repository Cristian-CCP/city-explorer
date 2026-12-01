FROM node:20.18.1-alpine3.20 AS deps-dev
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --no-audit --no-fund

FROM deps-dev AS test
COPY src ./src
COPY tests ./tests
RUN npm test -- --ci

FROM node:20.18.1-alpine3.20 AS deps-prod
WORKDIR /app
ENV NODE_ENV=production
COPY package.json package-lock.json ./
RUN npm ci --omit=dev --ignore-scripts --no-audit --no-fund

FROM node:20.18.1-alpine3.20 AS runtime
WORKDIR /app
ENV NODE_ENV=production \
    PORT=3000 \
    HOST=0.0.0.0 \
    DATA_FILE=/app/data/cities.json

RUN mkdir -p /app/data && chown -R node:node /app/data

COPY --from=deps-prod --chown=node:node /app/node_modules ./node_modules
COPY --chown=node:node package.json ./package.json
COPY --chown=node:node src ./src

VOLUME ["/app/data"]
USER node
EXPOSE 3000

HEALTHCHECK --interval=10s --timeout=3s --start-period=5s --retries=3 \
  CMD wget -qO- http://127.0.0.1:${PORT:-3000}/health > /dev/null || exit 1

CMD ["node", "src/server.js"]
