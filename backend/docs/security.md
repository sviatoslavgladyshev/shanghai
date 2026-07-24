# Security

- Private RDS subnets; private, encrypted S3 with public access blocked.
- TLS, WAF in production, explicit CORS, request/body/pagination limits.
- Argon2id, short JWTs, hashed rotating refresh tokens and reuse detection.
- Parameterized SQL and strict Zod input validation.
- Random upload keys, short presigned URLs, MIME/size checks and completion HEAD.
- Least-privilege task roles; secrets supplied by Secrets Manager.
- Audit tables for privileged mutations and moderation state machines.
- Run `git diff --check` and a secret scanner such as Gitleaks in CI.

File signatures, malware scanning, WAF managed rules and penetration testing
remain production-hardening gates.
