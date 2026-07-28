# Ateno Business

Static Next.js business portal hosted from a private S3 bucket through
CloudFront. CDK writes `runtime-config.json` during deployment, so AWS-generated
API, Cognito and portal values are not baked into the browser build.

## UI-only preview (no Cognito / live API)

Use fixtures for dashboard styling and section work:

```bash
npm install
cp public/runtime-config.ui-preview.example.json public/runtime-config.json
npm run dev
```

Requires `"environment":"dev_preview"` and `"authMode":"mock"`. Production
configs cannot select mock auth.

## Integration preview (real AWS API + Cognito)

```bash
npm install
cp public/runtime-config.dev-preview.example.json public/runtime-config.json
npm run dev
```

Production is built normally. Do not copy a preview runtime file into `out`.
CDK writes `runtime-config.json` with `"environment":"production"` during
deployment:

```bash
npm test
npm run typecheck
npm run build
cd ../../backend/infrastructure/cdk
npx cdk synth
```

The runtime file contains public identifiers only. Never put VAPID private
keys, APNs credentials, database credentials, or any Cognito client secret in
it. The browser Cognito client uses authorization code flow with PKCE and has
no secret.
