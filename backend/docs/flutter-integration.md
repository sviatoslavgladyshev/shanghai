# Flutter integration

Set only public client configuration:

```bash
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8080
```

Store refresh tokens in Keychain/Keystore, serialize refresh requests through a
single in-flight future, retry the original request once, and clear the session
on permanent refresh failure. Do not put AWS, AMap server, database or signing
secrets in Dart defines. Replace `DemoDiscoveryRepository` screen-by-screen;
connect each feature to the replacement API and verify it before enabling it.

`API_BASE_URL` has no compiled fallback. Supply the complete versioned API
prefix, including `/api/v1`:

```json
{
  "API_BASE_URL": "https://api.example.com/api/v1",
  "AMAP_WEB_KEY": "replace-me",
  "AMAP_SECURITY_CODE": "replace-me"
}
```

```bash
flutter run --dart-define-from-file=.env.json
```

Do not use the temporary HTTP ALB endpoint for production authentication.
