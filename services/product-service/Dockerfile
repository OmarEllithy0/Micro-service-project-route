FROM node:20-alpine

WORKDIR /app

COPY package*.json ./
RUN npm ci --omit=dev

COPY src ./src

ENV PORT=3002

USER node
EXPOSE 3002

CMD ["node", "src/index.js"]
