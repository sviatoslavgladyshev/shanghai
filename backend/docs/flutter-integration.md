# Flutter integration

Set only public client configuration:

```bash
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8080
```

Store refresh tokens in Keychain/Keystore, serialize refresh requests through a
single in-flight future, retry the original request once, and clear the session
on permanent refresh failure. Do not put AWS, AMap server, database or signing
secrets in Dart defines. AMap **web** keys for the Flutter map are loaded at
runtime from `GET /api/v1/map/config` (ECS env on the API). Optional local
`AMAP_WEB_KEY` / `AMAP_SECURITY_CODE` are debug / `dev_preview` fallback only.

Replace `DemoDiscoveryRepository` screen-by-screen; connect each feature to the
replacement API and verify it before enabling it.

`API_BASE_URL` has no compiled fallback. Supply the API origin (with or without
`/api/v1`; the client normalizes):

```json
{
  "API_BASE_URL": "https://api.example.com"
}
```

```bash
flutter run --dart-define-from-file=.env.json
```

Do not use the temporary HTTP ALB endpoint for production authentication.
