# Ateno China

A travel-discovery platform that helps visitors find, save and book places in China. It includes a Flutter mobile app, three Next.js web apps, a Fastify + PostGIS backend and AWS infrastructure defined as code, all in one repository.

## What it does

**For travellers (mobile app)**
- Explore places on an AMap-powered map, with multilingual names and details
- Read and write reviews, save favourites and organise them into trips
- Book services, message businesses and use coupons and a wallet
- A "Useful China" guide with practical information for first-time visitors
- Sign in with Apple or Google; push notifications; English, Chinese and Russian UI

**For businesses (business dashboard)**
- Claim and manage a business listing, posts, inventory and catalogues
- Handle bookings, coupons and customer conversations
- Import place data from AMap

**For the platform team (admin console)**
- Manage users, businesses and team invitations
- Support tools and an audit log

**Public web** renders shareable links to places and collections.

## Architecture

```mermaid
flowchart LR
  Mobile[Flutter app] --> API
  Business[Business dashboard] --> API
  Admin[Admin console] --> API
  Public[Public web] --> API
  API[Fastify API] --> PG[(PostgreSQL + PostGIS)]
  API --> S3[(S3 storage)]
  API --> AMap[AMap]
  API --> Cognito[Cognito auth]
  Worker[Notification worker] --> PG
  Worker --> SNS[SNS / Web Push]
```

The backend is a modular monolith: one deployable API with clear module boundaries (auth, places, reviews, bookings, messaging, commerce, coupons, wallet, notifications, uploads, platform admin and more). External services (AMap, translation, storage, queue, email, auth) sit behind interfaces, so the core keeps working when one of them is unavailable. A separate worker delivers notifications from a Postgres-backed event queue (iOS push via SNS, web push), with retries and per-user preferences.

## Tech stack

| Layer | Technologies |
| --- | --- |
| Mobile | Flutter, Dart, AMap, Apple / Google sign-in, local notifications, secure storage |
| Web | Next.js 15, React 19, TypeScript, Tailwind CSS, TanStack Query |
| Backend | Node.js, Fastify 5, TypeScript, Zod, PostgreSQL + PostGIS, OpenAPI / Swagger |
| Infrastructure | AWS CDK (RDS, S3, Cognito, SES, SNS, CloudFront), Docker Compose |
| Testing | Vitest (backend and web), Flutter widget tests |

## Repository layout

```
lib/                    Flutter app (features/discovery, features/platform, ui, services)
packages/               Shared Flutter packages (liquid_glass_widgets)
apps/business-web/      Business dashboard (Next.js)
apps/platform-admin-web/ Admin console (Next.js)
apps/public-web/        Public share pages (Next.js)
backend/apps/api/       REST API, migrations, seed data
backend/apps/worker/    Notification delivery worker
backend/infrastructure/ AWS CDK stacks
backend/docs/           Architecture, API, security, operations, cost notes
docs/                   Setup guides (AMap, AWS beta deployment, moderation)
```

## Running locally

**Backend** (needs Docker and Node.js 22+)

```bash
cd backend
cp .env.example .env
docker compose up -d postgres minio mailpit
npm install
npm run db:migrate
npm run db:seed
npm run dev
```

The API runs at `http://localhost:8080/api/v1` with Swagger docs at `http://localhost:8080/docs`. The seed script loads fictional sample places in several cities and prints demo logins.

**Web apps**

```bash
cd apps/business-web && npm install && npm run dev        # http://localhost:3000
cd apps/platform-admin-web && npm install && npm run dev  # http://localhost:3001
cd apps/public-web && npm install && npm run dev          # http://localhost:3002
```

**Mobile app**

```bash
cp .env.example .env
flutter pub get
flutter run
```

**Tests**

```bash
cd backend && npm test
cd apps/business-web && npm test
flutter test
```

## Documentation

- [Architecture](backend/docs/architecture.md)
- [API](backend/docs/api.md)
- [Authentication](backend/docs/authentication.md)
- [Security](backend/docs/security.md)
- [Operations](backend/docs/operations.md)
- [Cost estimate](backend/docs/cost-estimate.md)
- [AMap integration](backend/docs/amap-integration.md)
- [AWS beta deployment](docs/aws-beta-deployment.md)
