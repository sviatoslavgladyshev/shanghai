FROM node:22-alpine AS build
WORKDIR /app
COPY package.json ./
COPY apps/database-config/package.json apps/database-config/package.json
COPY apps/api/package.json apps/api/package.json
RUN npm install --workspace @ateno/database-config --workspace @ateno/api
COPY apps/database-config apps/database-config
COPY apps/api apps/api
RUN npm --workspace @ateno/database-config run build
RUN npm --workspace @ateno/api run build

FROM node:22-alpine
ENV NODE_ENV=production
WORKDIR /app
COPY --from=build /app/node_modules node_modules
COPY --from=build /app/apps/database-config apps/database-config
COPY --from=build /app/apps/api/dist dist
COPY --from=build /app/apps/api/src/database/migrations dist/database/migrations
COPY --from=build /app/apps/api/assets assets
COPY certs/rds-global-bundle.pem certs/rds-global-bundle.pem
USER node
EXPOSE 8080
CMD ["node", "dist/server.js"]
