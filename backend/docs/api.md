# API

All endpoints live under `/api/v1` and return `{data: ...}` or:

```json
{"error":{"code":"PLACE_NOT_FOUND","message":"The requested place was not found.","requestId":"..."}}
```

Implemented: health/readiness, auth, profile, places/list/map/detail,
reviews CRUD/helpful, favorites, collections and uploads. Swagger is available
at `/docs` outside production. Pagination is cursor-based; list limits and map
area are capped. Write retries use `Idempotency-Key` where duplication matters.
