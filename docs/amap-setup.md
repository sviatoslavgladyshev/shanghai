# AMap setup for mainland China

The Flutter map screen uses the official AMap JavaScript API 2.0 inside the
existing WebView integration. It does not depend on Google Maps.

## Flutter (consumer app)

Production Flutter builds **do not** ship AMap keys in `.env` or dart-defines.
The app loads them at runtime from the AWS-hosted API:

`GET /api/v1/map/config` → `{ enabled, webKey, securityCode }`

Those values come from the API task, which injects
`AMAP_WEB_KEY` / `AMAP_SECURITY_CODE` from AWS Secrets Manager at container
start. The Flutter app never talks to Secrets Manager itself — only to
`/map/config`. The server key (`AMAP_SERVER_KEY`) is never returned to clients.

Debug / `dev_preview` only: if the API is unavailable or returns `enabled:
false`, the map may fall back to local `AMAP_WEB_KEY` / `AMAP_SECURITY_CODE`
from root `.env` or `--dart-define-from-file=.env.json`.

The map opens on demand when the user taps a business address or the route
button, and provides pan/zoom gestures, an AMap marker, scale controls, and
geolocation.

AMap requires keys created after 2 December 2021 to be used with a security
key. For production, do not ship the security key as a client-side secret in
the binary. Serving keys from the API removes them from the IPA/APK; the
WebView still needs them at runtime. Longer term, follow AMap's recommendation
to generate/proxy the JS API request URL from the shared backend:
<https://lbs.amap.com/api/javascript-api-v2/guide/abc/jscode>.

## Business portal (locations + onboarding import)

The business web portal searches real places through the API
(`GET /api/v1/business/amap/search`) using `AMAP_SERVER_KEY` (alias:
`AMAP_WEB_SERVICE_KEY`). Browser bundles never receive the Web服务 key.

Interactive map preview uses the JS API when `AMAP_WEB_KEY` (and optional
`AMAP_SECURITY_CODE`) are set on the API service
(`GET /api/v1/business/amap/map-config`). Without the web key, the UI still
searches via the server and can continue with textual address + coordinates.

**Onboarding import:** `/onboarding/business` offers “Find your business on
the map”. Flow: search → confirm/adjust marker → review profile (claim
checkbox inline). Endpoints:

- `GET /api/v1/business/amap/poi/:poiId`
- `POST /api/v1/business/amap/import`
- `POST /api/v1/businesses/:id/confirm-import`
- `POST /api/v1/businesses/:id/claim`
- `POST /api/v1/businesses/:id/resolve-metro` — nearest subway via
  `place/around` (`types=150500`)

Import stores `amap_poi_id`, source metadata, and `claim_status` (default
pending after submit). On import the API also:

- resolves `businesses.metro` from the nearest subway station
- parses AMap `opentime` into `business_schedules` (defaults to 09:00–21:00
  daily when hours are missing)
- creates a default bookable service on the imported location
- creates an active 10% first-booking welcome coupon

Profiles stay `verification_state=PENDING` until an
admin verifies them. Do not import AMap photos.

**Product copy:** do not name AMap in end-user UI labels/descriptions. Keep
AMap disclosure in legal documents and this engineering setup guide.

## Backend / AWS

1. Register an AMap developer account at <https://lbs.amap.com/>.
2. Create an application with a **Web (JS API)** key and a **Web service**
   (REST) key.
3. Store keys once in Secrets Manager (JSON). Local `.env` is only for
   laptop / Docker Compose — **not** required for CDK deploys:

```bash
# Secret name (dev): ateno/dev/amap
# JSON shape:
# {
#   "serverKey": "<Web服务 REST key>",
#   "webKey": "<JS API key>",
#   "securityCode": "<security js code>"
# }

aws secretsmanager put-secret-value \
  --secret-id ateno/dev/amap \
  --secret-string '{"serverKey":"...","webKey":"...","securityCode":"..."}'
```

4. Point the stack at that secret via `amapSecretArn` in
   `backend/infrastructure/cdk/config/<env>.json` (or `AMAP_SECRET_ARN` at
   synth time). ECS injects `AMAP_SERVER_KEY` / `AMAP_WEB_KEY` /
   `AMAP_SECURITY_CODE` from the JSON fields at task start.

Updating keys later only needs `put-secret-value` + an ECS service restart
(or wait for the next task recycle). You do **not** need to re-export keys
into the shell before every `cdk deploy`.

Local backend still uses:

```bash
# backend/.env.local (local only)
AMAP_SERVER_KEY=your-rest-key
AMAP_WEB_KEY=your-js-key
AMAP_SECURITY_CODE=your-security-js-code
```

Do **not** put the Web服务 key in `NEXT_PUBLIC_*` or any client bundle.
Portal map keys are served only via authenticated `map-config`.

Official marker documentation:
<https://lbs.amap.com/api/javascript-api-v2/tutorails/add-marker>.

Official geolocation documentation:
<https://lbs.amap.com/api/javascript-api-v2/guide/services/geolocation>.
