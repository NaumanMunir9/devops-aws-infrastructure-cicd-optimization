# AWS Infrastructure & CI/CD Optimization Platform

> Production-grade AWS infrastructure management with automated deployments, monitoring, and self-healing — built for teams that need 99.9% uptime without the operational overhead.

## Problem Statement

Growing platforms accumulate infrastructure debt fast. Deployments are manual or half-automated, monitoring is reactive (you find out about outages from users, not alerts), and environment drift between staging and production causes silent failures. When the CI/CD pipeline takes 20 minutes and deploys are scary, teams ship slower. When there's no health-check automation, a single bad deploy can take down the platform for hours before anyone notices.

## Solution Overview

This repo provides a complete AWS infrastructure stack managed by Terraform, with ECS Fargate for container orchestration, multi-stage GitHub Actions CI/CD (build → test → deploy staging → approve → deploy production), CloudWatch-based monitoring with automated alarms, and health-check scripts for rapid incident detection. Every component is code-managed, reproducible, and designed for the "I need to debug this at 2am" scenario.

## Architecture

See [architecture.md](architecture.md) for detailed Mermaid diagrams covering:
1. High-level infrastructure — VPC, ECS, RDS, ALB, CloudWatch
2. CI/CD pipeline flow — GitHub Actions build → test → deploy with environment gates
3. Monitoring and alerting — CloudWatch metrics → SNS → notification channels
4. Network topology — VPC subnets, NAT, security groups, ALB routing

## Tech Stack

| Layer | Technology |
|---|---|
| Cloud | AWS (EC2, ECS Fargate, RDS, S3, Lambda, VPC) |
| IaC | Terraform >= 1.6 (AWS provider ~> 5.40) |
| Containers | Docker + ECS Fargate |
| CI/CD | GitHub Actions (multi-environment) |
| Monitoring | CloudWatch Alarms + SNS + CloudWatch Dashboards |
| Security | VPC isolation, IAM least-privilege, Security Groups, SSM |
| Languages | Python (Lambda functions), Bash (automation scripts) |

## Prerequisites

- [ ] Terraform >= 1.6 installed (`brew install terraform`)
- [ ] AWS CLI v2 configured (`aws configure`)
- [ ] Docker installed (`brew install docker` or [docker.com](https://docker.com))
- [ ] GitHub repo with Actions enabled
- [ ] AWS account with permissions for VPC, ECS, RDS, S3, CloudWatch, IAM, Lambda

## Quick Start

```bash
git clone https://github.com/NaumanMunir9/devops-aws-infrastructure-cicd-optimization.git
cd devops-aws-infrastructure-cicd-optimization

# Check prerequisites
./scripts/prerequisites.sh

# Initialize Terraform
cd terraform
terraform init

# Plan for staging
terraform plan -var-file=environments/staging.tfvars -out=tfplan

# Review the plan, then apply
terraform apply tfplan
```

## Detailed Deployment Steps

### Step 1 — Configure Remote State (First Time Only)

```bash
# Create S3 bucket for state + DynamoDB for locking
aws s3 mb s3://your-company-tfstate --region us-east-1
aws dynamodb create-table \
  --table-name terraform-locks \
  --attribute-definitions AttributeName=LockID,AttributeType=S \
  --key-schema AttributeName=LockID,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST
```

Update `terraform/versions.tf` with your bucket name and initialize:
```bash
cd terraform
terraform init
```

### Step 2 — Deploy Networking Layer

The networking module creates VPC, public/private subnets across 2 AZs, NAT Gateway, and route tables:
```bash
terraform plan -var-file=environments/staging.tfvars -target=module.networking
terraform apply -var-file=environments/staging.tfvars -target=module.networking
```

### Step 3 — Deploy ECS Cluster + Service

Build and push your Docker image, then deploy the ECS infrastructure:
```bash
# Build and push
docker build -t myapp:latest ./docker/
aws ecr get-login-password | docker login --username AWS --password-stdin <account>.dkr.ecr.us-east-1.amazonaws.com
docker tag myapp:latest <account>.dkr.ecr.us-east-1.amazonaws.com/myapp:latest
docker push <account>.dkr.ecr.us-east-1.amazonaws.com/myapp:latest

# Deploy ECS
terraform apply -var-file=environments/staging.tfvars -target=module.ecs
```

### Step 4 — Deploy Monitoring + Alarms

```bash
terraform apply -var-file=environments/staging.tfvars -target=module.monitoring
```

### Step 5 — Verify Health

```bash
./scripts/health-check.sh staging
```

## Configuration Reference

| Variable | Description | Default | Required |
|---|---|---|---|
| `project_name` | Project identifier for resource naming | — | Yes |
| `environment` | Environment name (staging/production) | — | Yes |
| `aws_region` | AWS region | `us-east-1` | No |
| `vpc_cidr` | VPC CIDR block | `10.0.0.0/16` | No |
| `container_image` | Docker image URI for ECS | — | Yes |
| `container_port` | Port the container listens on | `8080` | No |
| `container_cpu` | CPU units for ECS task | `256` | No |
| `container_memory` | Memory (MiB) for ECS task | `512` | No |
| `desired_count` | Number of ECS tasks | `2` | No |
| `rds_instance_class` | RDS instance size | `db.t3.micro` | No |
| `alarm_email` | Email for CloudWatch alarm notifications | — | Yes |
| `enable_https` | Enable HTTPS on ALB | `false` | No |

## Architecture Decisions

- **Why ECS Fargate over EKS:** EKS charges $0.10/hr ($73/mo) just for the control plane before any workloads. Fargate has zero control plane cost — you pay only for running tasks. For teams with <20 services, ECS is significantly cheaper and simpler to operate.
- **Why multi-AZ with NAT Gateway:** Single-AZ = single point of failure. NAT in each AZ ensures private subnet traffic routes locally. If one AZ goes down, the other keeps serving.
- **Why GitHub Actions over Jenkins:** Zero infrastructure to maintain. Jenkins requires an EC2 instance ($30-50/mo minimum), plugin management, security patches. GitHub Actions is free for public repos and $0.008/min for private.
- **Why CloudWatch over Datadog:** CloudWatch is native, no agent installation, no per-host licensing ($15-23/host/mo with Datadog). For AWS-centric infrastructure, CloudWatch + SNS covers 90% of monitoring needs at a fraction of the cost.
- **Why ALB health checks + custom scripts:** ALB health checks cover the container level. Custom scripts verify end-to-end: DNS → ALB → container → database → response. They catch issues ALB health checks miss (e.g., database connection pool exhaustion).

## Cost Estimate (Approximate — Staging)

| Resource | Monthly Cost |
|---|---|
| ECS Fargate (2 tasks, 0.25 vCPU, 512MB) | ~$18 |
| ALB | ~$22 |
| RDS db.t3.micro | ~$15 |
| NAT Gateway (1 AZ for staging) | ~$32 |
| CloudWatch (alarms + logs) | ~$5 |
| S3 (state + logs) | ~$1 |
| ECR | ~$1 |
| **Total (Staging)** | **~$94/month** |
| **Total (Production, 2 AZs, larger instances)** | **~$250/month** |

## Cleanup

```bash
# Destroy staging
cd terraform
terraform destroy -var-file=environments/staging.tfvars

# Destroy production (requires confirmation)
terraform destroy -var-file=environments/production.tfvars
```

## Author

**Nauman Munir** — Senior DevOps & Cloud Engineer

- 🔗 [LinkedIn](https://www.linkedin.com/in/muhammadnaumanshafi/)
- 💼 [Upwork](https://www.upwork.com/freelancers/~01bcb291153fc784dd?mp_source=share)
- 🐙 [GitHub](https://github.com/NaumanMunir9)

---
*Available for DevOps and Cloud Engineering engagements. Open to discussing your infrastructure challenges.*
