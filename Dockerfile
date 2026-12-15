FROM node:24-alpine AS build

WORKDIR /app

COPY package*.json ./
RUN npm ci

COPY . .
RUN npm run build

FROM node:24-alpine

RUN apk upgrade --no-cache

WORKDIR /app

ENV NODE_ENV=production

COPY package*.json ./
RUN npm ci --omit=dev && npm cache clean --force \
    && rm -rf /usr/local/lib/node_modules/npm \
    && rm -f /usr/local/bin/npm /usr/local/bin/npx

COPY --from=build /app/dist ./dist

ARG GIT_SHA
ARG BUILD_DATE

ENV GIT_SHA=${GIT_SHA}
ENV BUILD_DATE=${BUILD_DATE}

LABEL org.opencontainers.image.source="https://github.com/BLK185/Excuses-as-a-Service"

USER node

EXPOSE 3000

CMD ["node", "dist/main"]
