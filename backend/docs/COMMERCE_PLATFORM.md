# Ateno China commerce platform

## Authentication and authorization

AWS Cognito is the only identity provider. Mobile and web use separate public
clients with Authorization Code and PKCE. The API accepts Cognito **access**
tokens and verifies their signature, issuer, client ID, expiry and `token_use`.

The Cognito subject is the local `users.id`. Business role and location scope
come from PostgreSQL membership and staff records; clients and Cognito groups
cannot grant business access. After creating a Cognito business user, an
administrator must assign its subject to `business_memberships`.

## Local commands

```bash
docker compose up -d postgres minio
npm run db:migrate
npm run db:seed
npm run dev
npm --workspace @ateno/worker run dev
```

Run Flutter with the generated CDK outputs:

```bash
flutter run --dart-define-from-file=.env.json
```

`npm run db:seed` is for **local/dev only**. Production must not
re-seed the fixed demo business UUIDs; migration
`022_retire_commerce_demo_seed.sql` retires them from public discovery.

Run the portal:

```bash
cd apps/business-web
cp .env.example .env.local
npm run dev
```

## API surface

Bookings include public location/service/staff discovery, server-calculated
availability and pricing, creation with an idempotency key, customer detail,
cancellation, rescheduling and waitlist management. Business endpoints provide
filtered lists, details, status changes and validated rescheduling.

Coupons include discovery, detail, claim/unclaim, wallet, validation, business
listing, creation, activation and pause. All price and discount decisions are
calculated by the API inside the booking transaction.

Messaging includes conversation creation/list/detail, cursor-based incremental
message sync, idempotent sends, read state, close/reopen, business assignment,
customer reports, private internal notes and private S3 attachments. Attachment
upload is a three-step process: request a presigned URL, PUT the bytes directly
to S3, then include the attachment ID when sending the message. Downloads use
five-minute signed URLs.

Notifications include in-app state, unread counts, preferences, device
registration and rotation, VAPID subscriptions and delivery inspection. Domain
transactions write a durable event and notification. The worker locks pending
events with `SKIP LOCKED`, delivers through AWS SNS/VAPID, records attempts and
disables invalid destinations.

## Push setup

### AWS SNS and APNs

No third-party mobile SDK is used anywhere in the platform. Create an APNs platform
application in AWS SNS using an Apple token-signing key, then create one SNS
platform endpoint for each native APNs device token. Register only the resulting
SNS endpoint ARN through `/devices/register`; the worker publishes to it with
its IAM task role. Apple credentials stay in SNS and never enter a container or
client bundle.

The Android build receives authenticated in-app notifications by
polling. Standard Google Android background push requires an external Android
push service; Amazon SNS is an AWS broker but still delegates standard Android
delivery to such a provider. Amazon Device Messaging can be added for supported
Amazon devices without changing notification persistence.

### VAPID

Generate a key pair with:

```bash
backend/node_modules/.bin/web-push generate-vapid-keys --json
```

Store `subject`, `publicKey` and `privateKey` as one Secrets Manager JSON
secret. `subject` must be a `mailto:` or HTTPS contact. Only the public key is
provided to the web app as `NEXT_PUBLIC_VAPID_PUBLIC_KEY`.

Set `vapidSecretArn` in the target CDK configuration and set `workerEnabled` to
`true`. SNS delivery uses the ECS task role and has no application secret.

## Deep links

- `/bookings/{id}` opens booking detail.
- `/coupons/{id}` opens coupon detail.
- `/messages/{id}` opens a conversation.
- `/notifications` opens the notification center.

SNS, browser push and in-app records use the same `deepLink` value.

## Deployment gate

Production Cognito authentication requires HTTPS. Configure `domainName`,
`certificateArn`, production CORS origins, Cognito web callback/logout URLs,
SNS/APNs and VAPID configuration before deployment. CDK redirects HTTP to HTTPS when
the certificate is configured.

Validation before deployment:

```bash
npm run build
npm test
docker build --platform linux/arm64 -f apps/api/Dockerfile .
docker build --platform linux/arm64 -f apps/worker/Dockerfile .
npm run cdk:synth
cd ../apps/business-web && npm run typecheck && npm run build
cd ../.. && flutter analyze && flutter test
```

## Known beta limitations

- Messaging uses resilient 3–5 second polling rather than WebSockets.
- Malware scanning is represented by `scan_status`; connect an S3 event scanner
  before allowing arbitrary document types in production.
- Email, SMS and WeChat delivery remain provider interfaces only.
- Cognito business membership provisioning is an administrative operation.
