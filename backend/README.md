# Ateno China backend

Production-oriented modular monolith for the Flutter discovery app and future
business dashboard. It is the replacement for the removed legacy backend.

## Local start

```bash
cd backend
cp .env.example .env
docker compose up -d postgres minio mailpit
npm install
npm run db:migrate
npm run db:seed
npm run dev
```

API: `http://localhost:8080/api/v1`; Swagger: `http://localhost:8080/docs`.
Demo credentials are printed by the seed script. No AWS deployment is executed.

## Layout

- `apps/api`: Fastify REST API and PostgreSQL migrations.
- `apps/worker`: asynchronous translation/media/retention boundary.
- `infrastructure/cdk`: partition-aware AWS resource definitions.
- `docs`: architecture, integration, operations, security and migration notes.

## Implemented MVP slice

Auth registration/login/rotation/revocation, `/me`, multilingual PostGIS place
search, map bounds, place details, reviews with idempotency, favorites,
collections, presigned uploads, AMap provider boundary, structured errors,
request IDs, rate limits, OpenAPI, fictional multi-city seed data, Docker and
CDK. Claim/moderation/translation data models are present; their full workflow
handlers belong to the next milestone.
