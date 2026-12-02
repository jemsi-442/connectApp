FROM node:22-bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends openssl && rm -rf /var/lib/apt/lists/*
WORKDIR /app
COPY package*.json ./
RUN npm ci --no-audit --no-fund
COPY . .
RUN npm run build
RUN mkdir -p /app/media && chown node:node /app/media
USER node
EXPOSE 3000
CMD ["sh", "-c", "npm run migrate && exec node --require ./env.cjs dist/main.js"]
