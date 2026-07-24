# Operations

Health `/api/v1/health` is process-only; `/api/v1/ready` checks PostgreSQL.
Each ECS task runs the migration container first and starts the API container
only after migrations succeed. Migrations take a PostgreSQL advisory lock, so
concurrent rolling-replacement tasks cannot apply a migration twice. The first
migration enables PostGIS, `pg_trgm`, `citext`, and `pgcrypto`.

The development configuration intentionally has no domain/certificate and
therefore synthesizes a temporary HTTP listener. Never send production
credentials to it. To enable HTTPS, set both `domainName` and an ACM
`certificateArn` from `ap-east-1` in the environment JSON. CDK then creates a
443 listener and redirects port 80 to HTTPS. Point the domain's DNS record at
the emitted ALB DNS name.

ECS uses graceful
SIGTERM shutdown and structured JSON logs with request IDs. Production alarms:
ALB 5xx/latency, ECS unhealthy tasks/CPU/memory, RDS connections/storage/CPU,
SQS age/depth and DLQ messages. Queue functionality and the ECS worker are
explicitly disabled in the first deployment because the current worker is only
a placeholder and does not consume SQS safely. Enable PITR, deletion protection
and Multi-AZ. Roll back the image first; database migrations must be backward
compatible.
