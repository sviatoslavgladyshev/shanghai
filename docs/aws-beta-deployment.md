# AWS-generated HTTPS beta deployment

Target: account `729545760730`, region `ap-east-1`, stack
`AtenoChina-dev`.

No custom domain, Route 53 hosted zone, or ACM certificate is required. The
public API and business portal use separate AWS-generated CloudFront HTTPS
domains. The ALB remains an HTTP origin, but its security group accepts port 80
only from the AWS-managed CloudFront origin-facing prefix list.

## Public URLs and authentication

CloudFormation produces:

- `CloudFrontApiUrl`: the only API URL for Flutter and the portal.
- `BusinessPortalUrl`: the generated HTTPS portal URL.
- `AlbOriginUrl`: diagnostics only; never configure this in a client.
- `ApiReadinessUrl`: `<CloudFrontApiUrl>/api/v1/ready`.
- Cognito domain, hosted-login URL, user-pool ID, mobile client ID, and browser
  client ID.
- Production and sandbox SNS APNs platform-application ARNs.
- Worker status and container architecture.

The browser client has no secret and enables only OAuth authorization-code
flow. `react-oidc-context`/`oidc-client-ts` performs PKCE.

Generated callbacks:

- `https://<portal-distribution>.cloudfront.net/auth/callback`
- `http://localhost:3000/auth/callback`
- `http://127.0.0.1:3000/auth/callback`

Generated logout URLs:

- `https://<portal-distribution>.cloudfront.net/sign-in`
- `http://localhost:3000/sign-in`
- `http://127.0.0.1:3000/sign-in`

The API CORS allow-list is the generated portal origin plus those two localhost
origins.

## Required secrets and parameters

Create these Secrets Manager values before the approved deployment. Do not
commit their JSON files.

`ateno/dev/vapid`:

```text
VAPID subject: mailto:info@ateno.co
VAPID public key: BFo8ydRBnG3qhiIa3-ftKvaqnZIYzy9hJ_R8h7X1c-MFFlffeqX2CpOqN_O977NkEtXwBTQN56bO59Lqg50KMTA
VAPID private key: stored in AWS Secrets Manager secret ateno/dev/vapid
```

`ateno/dev/apns` (APNs token authentication):

```json
{
  "privateKey": "-----BEGIN PRIVATE KEY-----\n...\n-----END PRIVATE KEY-----",
  "keyId": "YOUR_KEY_ID",
  "teamId": "YOUR_TEAM_ID",
  "bundleId": "com.expand.com"
}
```

The `.p8` key is team-scoped and normally does not need to be recreated for a
bundle-ID change. The Apple App ID must be `com.expand.com` with Push
Notifications enabled. Xcode Runner uses the same identifier.

Creation commands:

```bash
aws secretsmanager create-secret \
  --region ap-east-1 \
  --name ateno/dev/vapid \
  --secret-string file:///secure/path/vapid.json

aws secretsmanager create-secret \
  --region ap-east-1 \
  --name ateno/dev/apns \
  --secret-string file:///secure/path/apns.json
```

`ateno/dev/apple-wallet` (Apple Wallet Pass Type signing — PEM contents only):

```json
{
  "certPem": "-----BEGIN CERTIFICATE-----\n...\n-----END CERTIFICATE-----",
  "keyPem": "-----BEGIN PRIVATE KEY-----\n...\n-----END PRIVATE KEY-----",
  "wwdrPem": "-----BEGIN CERTIFICATE-----\n...\n-----END CERTIFICATE-----"
}
```

Create the secret from local files without committing them:

```bash
python3 - <<'PY'
import json, pathlib
base = pathlib.Path.home() / ".ateno-secrets"
payload = {
  "certPem": (base / "apple-pass-cert.pem").read_text(),
  "keyPem": (base / "apple-pass-key.pem").read_text(),
  "wwdrPem": (base / "apple-wwdr-g4.pem").read_text(),
}
out = pathlib.Path("/tmp/ateno-apple-wallet-secret.json")
out.write_text(json.dumps(payload))
print(out)
PY

aws secretsmanager create-secret \
  --region ap-east-1 \
  --name ateno/dev/apple-wallet \
  --secret-string file:///tmp/ateno-apple-wallet-secret.json

rm -P /tmp/ateno-apple-wallet-secret.json

# Wire into CDK / deploy:
export APPLE_WALLET_SECRET_ARN=$(aws secretsmanager describe-secret \
  --region ap-east-1 \
  --secret-id ateno/dev/apple-wallet \
  --query ARN --output text)
```

ECS injects `APPLE_PASS_CERT_PEM`, `APPLE_PASS_KEY_PEM`, and
`APPLE_WWDR_CERT_PEM` from that secret. Pass Type metadata is set as ordinary
task environment (not secret):

- `APPLE_PASS_TYPE_IDENTIFIER=pass.co.ateno.booking`
- `APPLE_TEAM_IDENTIFIER=D826CAY3JP`
- `APPLE_PASS_ORGANIZATION=Ateno Inc.`

Do not put PEM values into source-controlled infrastructure JSON.

Required CDK parameters:

- `VapidSecretArn`: VAPID secret ARN (NoEcho).
- `VapidPublicKey`: the matching public key; this is the only VAPID value
  written to the portal runtime configuration.
- `ApnsSecretArn`: APNs secret ARN (NoEcho).
- `BusinessId`: beta business UUID.

The stack itself generates the RDS `username`/`password` secret. ECS receives
the username and password through ECS secret mappings, never ordinary
environment variables.

API environment:

`NODE_ENV`, `PORT`, `LOG_LEVEL`, `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_SSL`,
`COGNITO_USER_POOL_ID`, `COGNITO_CLIENT_IDS`, `COGNITO_DOMAIN`,
`BUSINESS_PORTAL_URL`, `PLATFORM_ADMIN_PORTAL_URL`,
`PLATFORM_ADMIN_INVITATION_TTL_HOURS`, `PLATFORM_ADMIN_INVITE_FROM_EMAIL`,
`CORS_ORIGINS`, `S3_BUCKET`, `S3_REGION`, `S3_FORCE_PATH_STYLE`,
`AMAP_BASE_URL`; secrets: `DB_USER`, `DB_PASSWORD`.

Worker environment:

`NODE_ENV`, `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_SSL`; secrets: `DB_USER`,
`DB_PASSWORD`, `VAPID_SUBJECT`, `VAPID_PUBLIC_KEY`, `VAPID_PRIVATE_KEY`.

Android is polling-only. The worker explicitly publishes SNS background
notifications only to iOS endpoint ARNs.

## Resources in the final diff

- VPC across two AZs: two public and two private subnets, route tables, internet
  gateway, one NAT gateway, and security groups.
- Private single-AZ PostgreSQL 16.14 `db.t4g.micro`, subnet group, generated
  database secret, encryption, backups, and 30 GiB autoscaling storage.
- ECS cluster with Container Insights, ARM64 API task/service, ARM64 worker
  task/service, CloudWatch log groups, IAM task/execution roles.
- Internet-facing ALB used only as a CloudFront origin, listener, target group,
  and readiness health check at `/api/v1/ready`.
- API CloudFront distribution: HTTPS redirect, all HTTP methods, caching
  disabled, and all viewer headers except `Host`, all cookies, and all query
  strings forwarded. This includes `Authorization`.
- Private S3 portal bucket, origin access control, CloudFront distribution,
  clean-URL CloudFront Function, deployment custom resource, and uncached
  `runtime-config.json`/`push-sw.js`.
- Private versioned media S3 bucket.
- Cognito user pool, AWS-managed domain, public mobile client, and public
  business-browser client.
- APNs Secrets Manager reader/provider Lambda and two custom resources that
  manage SNS `APNS` and `APNS_SANDBOX` platform applications.
- Small CDK provider Lambdas/IAM roles used for the CloudFront prefix-list
  lookup, portal deployment, and beta bucket cleanup.

API and worker use deployment circuit breakers with rollback, and
`minimumHealthyPercent: 0` / `maximumHealthyPercent: 200` for one-task beta
services. The API task runs the advisory-lock-protected migration container to
completion before the API container starts.

## Estimated monthly fixed cost

Using 730 hours/month and low traffic:

- NAT gateway: approximately `$47–55`, plus processed data.
- ALB: `$20.22` (`$0.0277/hour`), plus LCUs (`$0.0088/LCU-hour`).
- RDS `db.t4g.micro`: `$20.44` (`$0.028/hour`) plus roughly `$4–6` for 30 GiB
  storage/backups beyond the included allowance.
- Two always-on ARM64 Fargate tasks (each 0.25 vCPU / 0.5 GiB):
  approximately `$16–22`.
- Two CloudFront distributions, S3, CloudWatch, Secrets Manager, Cognito, SNS,
  and provider Lambdas: usage-based; usually low single digits for a small beta.

Expected baseline: roughly **$108–125/month**, before meaningful data transfer,
ALB LCU, logs, snapshots, or high Cognito/SNS usage. The NAT gateway is the
largest fixed-cost item. A cheaper dev variant can place Fargate tasks in public
subnets with locked-down inbound rules and no NAT (saving roughly `$47–55`);
the tradeoff is public task IPs and weaker network isolation. This beta keeps
the requested private-task/private-RDS architecture.

## Verification and deployment commands

Already run successfully:

```bash
cd backend
npm test
npm run build --workspaces --if-present
docker build --platform linux/arm64 -f apps/api/Dockerfile -t ateno-api:beta .
docker build --platform linux/arm64 -f apps/worker/Dockerfile -t ateno-worker:beta .

cd ../apps/business-web
npm run typecheck
npm run build

cd ../..
flutter analyze
flutter test

cd backend/infrastructure/cdk
npx cdk synth AtenoChina-dev -c environment=dev
npx cdk diff AtenoChina-dev -c environment=dev --no-change-set
```

After explicit approval only:

```bash
cd backend/infrastructure/cdk
npx cdk deploy AtenoChina-dev \
  -c environment=dev \
  --parameters VapidSecretArn=<VAPID_SECRET_ARN> \
  --parameters VapidPublicKey=<VAPID_PUBLIC_KEY> \
  --parameters ApnsSecretArn=<APNS_SECRET_ARN> \
  --parameters BusinessId=<BUSINESS_UUID> \
  --require-approval never
```

CDK publishes content-addressed ARM64 API and worker assets to the bootstrap ECR
repository before CloudFormation creates the ECS services; there is no `latest`
dependency.

After deployment:

```bash
aws cloudformation describe-stacks \
  --region ap-east-1 \
  --stack-name AtenoChina-dev \
  --query 'Stacks[0].Outputs'

flutter run \
  --dart-define=API_BASE_URL=<CloudFrontApiUrl> \
  --dart-define=COGNITO_DOMAIN=<CognitoDomain> \
  --dart-define=COGNITO_MOBILE_CLIENT_ID=<CognitoMobileClientId>
```

Open `BusinessPortalUrl`, complete Cognito login, call `ApiReadinessUrl`, then
test booking, messaging, coupon, browser push, iOS SNS delivery, and Android
polling. Never put `AlbOriginUrl` in Flutter or portal configuration.
