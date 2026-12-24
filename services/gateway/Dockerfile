FROM node:20-alpine

WORKDIR /app

COPY services/gateway/package*.json ./
RUN npm ci --omit=dev

COPY services/gateway/src ./src
COPY frontend ./frontend

ENV PORT=8080
ENV FRONTEND_DIR=/app/frontend

USER node
EXPOSE 8080

CMD ["node", "src/index.js"]
