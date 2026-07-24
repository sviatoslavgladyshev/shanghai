FROM node:22-alpine AS build
WORKDIR /app
COPY package.json ./
COPY apps/database-config/package.json apps/database-config/package.json
COPY apps/worker/package.json apps/worker/package.json
RUN npm install --workspace @ateno/database-config --workspace @ateno/worker
COPY apps/database-config apps/database-config
COPY apps/worker apps/worker
RUN npm --workspace @ateno/database-config run build
RUN npm --workspace @ateno/worker run build
FROM node:22-alpine
ENV NODE_ENV=production
WORKDIR /app
COPY --from=build /app/node_modules node_modules
COPY --from=build /app/apps/database-config apps/database-config
COPY --from=build /app/apps/worker/dist dist
COPY certs/rds-global-bundle.pem certs/rds-global-bundle.pem
USER node
CMD ["node","dist/index.js"]
