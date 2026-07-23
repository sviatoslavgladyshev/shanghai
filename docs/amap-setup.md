# AMap setup for mainland China

The Flutter map screen uses the official AMap JavaScript API 2.0 inside the
existing WebView integration. It does not depend on Google Maps.

1. Register an AMap developer account at <https://lbs.amap.com/>.
2. Create an application and a **Web (JS API)** key.
3. Copy its `key` and `securityJsCode`.
4. Copy `.env.example.json` to `.env.json`, put both values into the local
   file, and launch Flutter with:

```bash
flutter run --dart-define-from-file=.env.json
```

The ignored `.env.json` is local and must not be committed. The map opens on
demand when the user taps a business address or the route button, and provides
pan/zoom gestures, an AMap marker, scale controls, and geolocation.

AMap requires keys created after 2 December 2021 to be used with a security
key. For production, do not ship the security key as a client-side secret.
Follow AMap's current recommendation and generate/proxy the JS API request URL
from the shared backend:
<https://lbs.amap.com/api/javascript-api-v2/guide/abc/jscode>.

Official marker documentation:
<https://lbs.amap.com/api/javascript-api-v2/tutorails/add-marker>.

Official geolocation documentation:
<https://lbs.amap.com/api/javascript-api-v2/guide/services/geolocation>.
