# Cost and development topology

Prices change and `ap-east-1` is generally more expensive than US regions.
These are planning ranges for a continuously running, low-traffic service,
before tax and outbound transfer. Confirm them in AWS Pricing Calculator before
deployment.

## A. Current managed development architecture

- Internet-facing ALB across two public subnets.
- One ARM64 Fargate task in private subnets.
- One NAT gateway for task egress and ECR/Secrets/CloudWatch/Amap access.
- Private Single-AZ RDS PostgreSQL `db.t4g.micro`, 30 GB storage.
- S3, CloudWatch Logs, ECR asset storage and three Secrets Manager secrets.

Indicative monthly range:

| Resource | Monthly planning range (USD) |
|---|---:|
| NAT gateway, before processed data | 35–55 |
| ALB and light LCU usage | 20–35 |
| Fargate 0.25 vCPU / 0.5 GB ARM64 | 8–18 |
| RDS `db.t4g.micro` plus 30 GB | 25–55 |
| S3, ECR, logs, secrets, public IPv4/data | 5–20 |
| **Total** | **93–183** |

AWS charges NAT gateway-hours plus processed GB, ALB-hours plus LCUs, and RDS
instance-hours plus storage. Relevant official references:

- https://aws.amazon.com/vpc/pricing/
- https://aws.amazon.com/elasticloadbalancing/pricing/
- https://aws.amazon.com/fargate/pricing/
- https://aws.amazon.com/rds/postgresql/pricing/

This design keeps the API and database private and is close to the intended
production networking model, but the fixed NAT and ALB charges dominate a
small development workload.

## B. Cheaper development architecture

Keep the private RDS database and ALB, set `natGateways` to zero, place the
single Fargate task in public subnets with a public IP, and restrict inbound
traffic to the ALB security group. The task remains unreachable directly
because its security group accepts only ALB traffic, while its public address
provides outbound access.

Indicative total: **USD 55–125/month**, mainly saving the NAT gateway. Public
IPv4 and normal data-transfer charges remain.

An even cheaper disposable environment can run API and PostgreSQL/PostGIS on
one small EC2 instance, usually around **USD 20–50/month**, but it removes RDS
backups/patching, database isolation, independent scaling and most meaningful
high availability.

## C. Tradeoffs

| Option | Advantages | Tradeoffs |
|---|---|---|
| Current private Fargate + NAT + RDS | Managed, private workloads, production-like | Highest fixed dev cost; one NAT is not AZ-resilient |
| Public-IP Fargate + ALB + private RDS | Retains managed compute/database; removes NAT cost | Task has a public address; stricter security-group review required |
| Single EC2 with containers | Lowest fixed cost, simple previews | Manual operations, single failure domain, weaker isolation and recovery |

For production, use two tasks, Multi-AZ RDS, one NAT per AZ or carefully
designed VPC endpoints, deletion protection, alarms and HTTPS. Production
commonly starts around **USD 300–650/month** before meaningful traffic.
