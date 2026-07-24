# International to AWS China migration

AWS China requires a separate approved account and uses partition `aws-cn`.
Never copy ARNs or assume `.amazonaws.com`; CDK tokens and SDK endpoint
resolution must construct them. Verify service availability in `cn-north-1`
and `cn-northwest-1`, especially SES, WAF, CloudFront and Cognito.

Before cutover: obtain required domain/ICP approvals; provision an isolated
China environment; export PostgreSQL consistently and restore/test PostGIS;
copy S3 objects with checksums; migrate users with forced session rotation and
document identity-provider risks; lower DNS TTL; shadow-test reads. Validate on
China Mobile, Unicom and Telecom. Cut over DNS after reconciliation, keep the
international stack read-only during the rollback window, and reverse DNS if
error/latency/data checks fail.
