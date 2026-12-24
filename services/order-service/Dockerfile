FROM node:20-alpine

WORKDIR /app

COPY package*.json ./
RUN npm ci --omit=dev

COPY src ./src

ENV PORT=3003

USER node
EXPOSE 3003

CMD ["node", "src/index.js"]
