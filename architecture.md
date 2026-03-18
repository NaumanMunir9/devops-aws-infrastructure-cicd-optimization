# Architecture — AWS Infrastructure & CI/CD Optimization

## 1. High-Level Infrastructure

```mermaid
flowchart TB
    subgraph Internet["🌐 Internet"]
        Users["👥 Users"]
        GH["🐙 GitHub\nActions CI/CD"]
    end

    subgraph AWS["☁️ AWS Account"]
        subgraph VPC["🔒 VPC (10.0.0.0/16)"]
            subgraph Public["📡 Public Subnets"]
                ALB["⚖️ Application\nLoad Balancer"]
                NAT["🔄 NAT Gateway"]
            end

            subgraph Private["🔐 Private Subnets"]
                subgraph ECS["📦 ECS Fargate Cluster"]
                    Task1["🐳 Task 1\n(AZ-a)"]
                    Task2["🐳 Task 2\n(AZ-b)"]
                end
                RDS["🗄️ RDS PostgreSQL\n(Multi-AZ)"]
            end
        end

        ECR["📦 ECR\nContainer Registry"]
        S3["🗂️ S3\nStatic Assets + Logs"]
        CW["📊 CloudWatch\nMetrics + Alarms"]
        SNS["📧 SNS\nAlert Notifications"]
    end

    Users --> ALB
    ALB --> Task1
    ALB --> Task2
    Task1 --> RDS
    Task2 --> RDS
    Task1 -.-> S3
    GH --> ECR
    ECR -.-> ECS
    ECS -.-> CW
    CW --> SNS
    Private --> NAT --> Internet

    style VPC fill:#e3f2fd,stroke:#1565c0
    style ECS fill:#e8f5e9,stroke:#2e7d32
    style Public fill:#fff3e0,stroke:#e65100
    style Private fill:#fce4ec,stroke:#c62828
```

## 2. CI/CD Pipeline Flow

```mermaid
sequenceDiagram
    participant Dev as 👨‍💻 Developer
    participant GH as 🐙 GitHub
    participant CI as ⚙️ GitHub Actions
    participant ECR as 📦 ECR
    participant ECS_S as 🟢 ECS Staging
    participant ECS_P as 🔴 ECS Production

    Dev->>GH: Push to feature branch
    GH->>CI: Trigger CI workflow
    CI->>CI: Run linting + unit tests
    CI->>CI: Build Docker image
    CI->>CI: Run integration tests
    CI-->>GH: ✅ CI passed (or ❌ failed)

    Dev->>GH: Open PR to main
    GH->>CI: Trigger CI + plan
    CI-->>GH: Post test results + plan as PR comment

    Dev->>GH: Merge PR to main
    GH->>CI: Trigger CD workflow
    CI->>ECR: Push image (tag: git SHA)
    CI->>ECS_S: Deploy to staging
    CI->>CI: Run smoke tests against staging
    CI-->>GH: ✅ Staging deployed

    Note over CI,ECS_P: Manual approval required

    Dev->>GH: Approve production deploy
    CI->>ECS_P: Deploy to production
    CI->>CI: Run health checks
    CI-->>GH: ✅ Production deployed
```

## 3. Monitoring and Alerting

```mermaid
flowchart LR
    subgraph Sources["📈 Metric Sources"]
        ECS["📦 ECS Tasks\nCPU, Memory"]
        ALB["⚖️ ALB\nRequest count, 5xx, latency"]
        RDS["🗄️ RDS\nConnections, CPU, IOPS"]
        Logs["📋 Application Logs\nError rates"]
    end

    subgraph CloudWatch["📊 CloudWatch"]
        Metrics["📉 Metrics"]
        Alarms["🚨 Alarms\nCPU > 80%\n5xx > 10/min\nLatency > 2s\nRDS CPU > 70%"]
        Dashboard["📊 Dashboard\nReal-time overview"]
    end

    subgraph Actions["🔔 Alert Actions"]
        SNS["📧 SNS Topic"]
        Email["✉️ Email\nAlerts"]
        Lambda["⚡ Lambda\nAuto-remediation"]
    end

    ECS --> Metrics
    ALB --> Metrics
    RDS --> Metrics
    Logs --> Metrics
    Metrics --> Alarms
    Metrics --> Dashboard
    Alarms --> SNS
    SNS --> Email
    SNS --> Lambda

    style Alarms fill:#ff9800,color:#000
    style Lambda fill:#4caf50,color:#fff
```

## 4. Network Topology

```mermaid
flowchart TB
    subgraph VPC["🔒 VPC: 10.0.0.0/16"]
        subgraph AZ_A["📍 AZ us-east-1a"]
            PubA["📡 Public: 10.0.1.0/24\nALB, NAT GW"]
            PrivA["🔐 Private: 10.0.10.0/24\nECS Tasks, RDS"]
        end

        subgraph AZ_B["📍 AZ us-east-1b"]
            PubB["📡 Public: 10.0.2.0/24\nALB"]
            PrivB["🔐 Private: 10.0.20.0/24\nECS Tasks, RDS Standby"]
        end

        IGW["🌐 Internet Gateway"]
        RT_Pub["📋 Public Route Table\n0.0.0.0/0 → IGW"]
        RT_Priv["📋 Private Route Table\n0.0.0.0/0 → NAT GW"]
    end

    IGW --> PubA
    IGW --> PubB
    RT_Pub -.-> PubA
    RT_Pub -.-> PubB
    RT_Priv -.-> PrivA
    RT_Priv -.-> PrivB
    PubA -.->|"NAT"| PrivA
    PubA -.->|"NAT"| PrivB

    style AZ_A fill:#e3f2fd,stroke:#1565c0
    style AZ_B fill:#e8f5e9,stroke:#2e7d32
```

## 5. Deployment Strategy — Rolling Update

```mermaid
flowchart LR
    subgraph Before["Before Deploy"]
        B1["🐳 v1.0 Task A"]
        B2["🐳 v1.0 Task B"]
    end

    subgraph During["Rolling Update"]
        D1["🐳 v1.0 Task A\n(draining)"]
        D2["🐳 v1.1 Task B\n(starting)"]
        D3["🐳 v1.1 Task C\n(healthy ✅)"]
    end

    subgraph After["After Deploy"]
        A1["🐳 v1.1 Task A"]
        A2["🐳 v1.1 Task B"]
    end

    Before -->|"ECS rolling\nupdate"| During -->|"health check\npassed"| After

    style Before fill:#fff3e0
    style During fill:#fff9c4
    style After fill:#e8f5e9
```
