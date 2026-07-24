# Architecture

```mermaid
flowchart LR
  Flutter --> ALB
  Dashboard --> ALB
  ALB --> API[Fastify modular monolith]
  API --> PG[(RDS PostgreSQL + PostGIS)]
  API --> S3[(Private S3)]
  API --> Q[SQS]
  API --> AMap
  Q --> Worker
  Worker --> PG
  Worker --> S3
  Worker --> Translation[Translation provider]
```

The API is a modular monolith. Interfaces exist only around AMap, translation,
storage, queue, email, search and authentication. PostgreSQL is authoritative;
the service remains usable when AMap or translation is unavailable.

```mermaid
erDiagram
  USERS ||--o{ SESSIONS : has
  USERS ||--o{ REVIEWS : writes
  USERS ||--o{ FAVORITES : saves
  USERS ||--o{ COLLECTIONS : owns
  PLACES ||--o{ REVIEWS : receives
  PLACES }o--o{ CATEGORIES : classified
  PLACES ||--o{ OPENING_HOURS : has
  BUSINESSES ||--o{ BUSINESS_MEMBERSHIPS : has
  USERS ||--o{ BUSINESS_MEMBERSHIPS : joins
  BUSINESSES ||--o{ PLACE_CLAIMS : submits
  PLACES ||--o{ PLACE_CLAIMS : claimed
```
