# AWS ECS Fargate DevSecOps Pipeline (GitHub Actions + Terraform + CodeDeploy)

A trunk-based DevSecOps pipeline for a Go microservice deployed to **Amazon ECS (Fargate)** using **GitHub Actions** (OIDC), **Amazon ECR**, **AWS CodeDeploy (Blue/Green)**, **Route 53 + ACM**, **AWS SSM Parameter Store**, and modular **Terraform** with remote **S3 state**.

---

## Architecture Overview

```mermaid
flowchart LR
    subgraph PR["Pull Request -> main (ci.yml)"]
        PRChecks["Go Checks: Gitleaks, golangci-lint,\nTests >= 80%, govulncheck, Trivy, CodeQL"]
        TFChecks["Terraform Checks (prod): fmt, validate,\nterraform test, tflint, Trivy IaC, plan"]
    end

    subgraph Main["Merge to main (main.yml)"]
        Gates["Security, Quality &\nCodeQL Quality Gate"]
        TFDev["Terraform Apply\n(dev)"]
        DevDeploy["Build & Push ECR (dev-<sha>)\nDeploy Dev ECS (Rolling)\nhttps://dev.prakriti.website"]
        Approval["GitHub Environment\nManual Approval (production)"]
        TFProd["Terraform Apply\n(prod)"]
        ProdDeploy["ECR Re-Tag (prod-<sha>, No Pull)\nCodeDeploy Blue/Green (:8080 Test)\nReroute -> https://prakriti.website"]
    end

    PRChecks --> Main
    TFChecks --> Main
    Gates --> TFDev --> DevDeploy --> Approval --> TFProd --> ProdDeploy
```

### AWS Infrastructure Diagram

![AWS Infrastructure Architecture](docs/aws-architecture.png)

### Key Features
- **Trunk-Based Branch Protection**: Direct pushes to `main` are blocked; PRs require passing CI checks (`PR Validation Pipeline`) and peer approval via `.github/CODEOWNERS`.
- **Shift-Left Security & Quality**: Gitleaks, Trivy FS/IaC scans, Gosec (`G101`), `golangci-lint`, `govulncheck`, **CodeQL (`security-extended,security-and-quality`) + CodeQL Quality Gate**, and a **≥ 80% Go unit test coverage gate**.
- **Zero-Secret AWS Auth**: GitHub Actions authenticates to AWS using **OIDC** (`aws-actions/configure-aws-credentials`) — no long-lived AWS access keys.
- **No-Pull Prod Image Promotion**: Prod re-tags the verified `dev-<sha>` image manifest directly inside ECR (`aws ecr batch-get-image` + `put-image`) without pulling or pushing Docker layers.
- **Rolling Dev & True Blue/Green Prod**:
  - **Dev (`dev.prakriti.website`)**: ECS Rolling updates with circuit breaker auto-rollback.
  - **Prod (`prakriti.website`)**: CodeDeploy Blue/Green (`CodeDeployDefault.ECSAllAtOnce`) pauses on test listener `:8080` (`STOP_DEPLOYMENT`) for verification before manual **Reroute traffic**, keeps Blue alive for `blue_termination_wait_minutes` (default `1440` min / 24h) until you click **Terminate original task set**, and auto-rolls back on `>= 5` ALB `5XX` errors in 1 minute.
- **Automated Drift Detection**: Daily scheduled (`06:00 UTC`) and manual `terraform plan -detailed-exitcode` checks across `dev` and `prod` that open a GitHub Issue if infrastructure drift is detected.

---

## Repository Layout

```text
.
├── .github/
│   ├── CODEOWNERS                          # Designated PR reviewers
│   ├── pull_request_template.md
│   └── workflows/
│       ├── ci.yml                          # PR checks: Go security/tests/CodeQL + Prod Terraform checks & PR comments
│       ├── main.yml                        # Merge to main: Gates -> TF Apply & Deploy Dev -> Approval -> TF Apply & Blue/Green Prod
│       └── terraform-drift.yml             # Scheduled/manual Dev & Prod drift detection
├── app/
│   ├── app.go                              # Go HTTP server (HTML dashboard on /, JSON on /api/info, /health)
│   ├── app_test.go                         # Unit tests
│   ├── main.go                             # Entrypoint (:8080)
│   ├── go.mod                              # Go 1.26.12
│   └── Dockerfile                          # Multi-stage Alpine build (non-root user)
├── docs/
│   └── aws-architecture.png                # AWS infrastructure architecture diagram
├── terraform/
│   ├── main.tf                             # S3 backend & module wiring
│   ├── variables.tf                        # Root input variables
│   ├── outputs.tf                          # Exported URLs, ARNs, and ECS/CodeDeploy names
│   ├── dev.tfvars                          # Dev workspace config (Rolling, dev.prakriti.website)
│   ├── prod.tfvars                         # Prod workspace config (Blue/Green, prakriti.website)
│   ├── .tflint.hcl                         # TFLint configuration
│   ├── tests/
│   │   └── environments.tftest.hcl         # Offline mocked Terraform native tests
│   └── modules/
│       ├── dns/                            # Route 53 Alias + wildcard ACM (*.prakriti.website + prakriti.website)
│       ├── ecs/                            # ECS cluster, task definition, ALB listeners, service & CodeDeploy
│       ├── networking/                     # Public subnets, route table, ALB & security groups in existing VPC
│       ├── security/                       # Existing ECR lookup, IAM roles & SSM Parameter Store secrets
│       └── sonarqube/                      # Optional SonarQube EC2 module (commented out in main.tf)
├── appspec.yaml                            # CodeDeploy ECS AppSpec template
├── taskdef.json                            # ECS Fargate Task Definition template
├── .gitleaks.toml                          # Gitleaks rules
└── README.md
```

---

## Prerequisites & One-Time Setup

1. **AWS Resources (Pre-existing / Manual)**:
   - **VPC & IGW**: `vpc-048ba1bc4b6c6e43c` (`10.0.0.0/16`) and `igw-0fa5d87c44372663f`
   - **Route 53 Public Hosted Zone**: `prakriti.website` (`Z03224501HRYWV0VD0DNE`)
   - **ECR Repository**: `enterprise-repo`
   - **Terraform S3 State Bucket**: `enterprise-terraform-state-271643857832` (`us-east-1`, versioning + encryption enabled)
   - **AWS IAM OIDC Provider**: `https://token.actions.githubusercontent.com` (audience `sts.amazonaws.com`)
   - **IAM Role**: `github-actions-ecs-deploy-role` with trust policy for `prakrit55/aws-devops` (`dev`, `prod`, `production`, `main`) and permissions for S3 state, Terraform resources, ECR, ECS, and CodeDeploy.
2. **GitHub Configuration**:
   - **Repository Secret**: `AWS_ROLE_TO_ASSUME` = `arn:aws:iam::271643857832:role/github-actions-ecs-deploy-role`
   - **Environments**: `dev`, `prod` (for CI checks), and `production` (with **Required reviewers** enabled for Prod deployment approval).
   - **Branch Protection (`main`)**: Require PR, `1` approving review, dismiss stale reviews, and require status check `PR Validation Pipeline`.

---

## Local Terraform Usage

Initialize per environment using its S3 state key:

```powershell
cd terraform

# Dev
terraform init -reconfigure -backend-config="key=dev/terraform.tfstate"
terraform plan -var-file="dev.tfvars"
terraform apply -var-file="dev.tfvars"

# Prod
terraform init -reconfigure -backend-config="key=prod/terraform.tfstate"
terraform plan -var-file="prod.tfvars"
terraform apply -var-file="prod.tfvars"

# Offline Terraform tests & formatting
terraform fmt -recursive -check
terraform test
```

Update runtime secret values in SSM Parameter Store after provisioning:

```powershell
aws ssm put-parameter --name "/enterprise/dev/API_KEY" --type "SecureString" --value "<dev-api-key>" --overwrite --region us-east-1
aws ssm put-parameter --name "/enterprise/prod/API_KEY" --type "SecureString" --value "<prod-api-key>" --overwrite --region us-east-1
```

---

## Prod Blue/Green Cutover & Rollback

1. **Test Green**: After `deploy-prod` finishes, inspect the new Green task set on the test listener (`http://<prod-alb-dns>:8080`).
2. **Cut Over Traffic**: In **AWS Console → CodeDeploy → Deployments**, click **Reroute traffic** to shift `100%` of `https://prakriti.website` to Green.
3. **Terminate Old Blue Tasks**: Blue remains warm for `blue_termination_wait_minutes` (`1440` minutes by default); click **Terminate original task set** whenever you are ready to delete Blue.
4. **Rollback**:
   - **Before terminating Blue**: Click **Stop and roll back deployment** in CodeDeploy (or automatic rollback triggers if ALB `5XX` errors hit `>= 5` in 1 minute).
   - **After terminating Blue**: Redeploy the previous task definition revision or `git revert` via PR to `main`.
