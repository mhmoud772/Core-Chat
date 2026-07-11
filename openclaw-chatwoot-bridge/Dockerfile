FROM node:24-bookworm-slim

WORKDIR /app

COPY package.json ./
COPY src ./src

ENV NODE_ENV=production
EXPOSE 8088

CMD ["node", "src/server.mjs"]
