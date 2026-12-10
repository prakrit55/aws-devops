# Enterprise AWS CI/CD Pipeline with CodePipeline, ECS Fargate & Terraform

A production-ready DevSecOps pipeline implemented with **AWS CodePipeline**, **AWS CodeBuild**, **AWS CodeDeploy**, **Amazon ECS (Fargate)**, and **Terraform**, integrating directly with **GitHub**.

---

## 🏗️ Architecture Overview

```mermaid
flowchart LR
    subgraph GitHub
        Commit["Git Push (main)"]
    end

    subgraph AWS CodePipeline
        Source["1. Source\n(CodeStar GitHub)"]
        Security["2. Security & SAST\n(CodeBuild + Trivy)"]
        Build["3. Build & Test\n(Pytest + Docker + ECR)"]
        Gate["4. Manual Approval\n(Production Gate)"]
        Deploy["5. ECS Blue/Green\n(CodeDeploy)"]
        Verify["6. Smoke Test\n(CodeBuild ALB Probe)"]
    end

    subgraph Amazon ECS
        ALB["Application Load Balancer\n(:80 Prod / :8080 Test)"]
        Fargate["ECS Fargate Tasks"]
        CW["CloudWatch 5xx Alarm\n(Auto-Rollback)"]
    end

    Commit --> Source --> Security --> Build --> Gate --> Deploy --> Verify
    Deploy --> Fargate
    ALB --> Fargate
    CW -.->|Trigger Rollback| Deploy
```

### Key Security & Reliability Features:
1. **DevSecOps Shift-Left**: Automated secret detection and vulnerability scanning (`trivy fs`) before building.
2. **Container Security**: Post-build image scan and automated SBOM generation.
3. **Artifact Integrity**: S3 bucket encrypted with AWS KMS customer-managed key (CMK) and versioning enabled.
4. **Zero-Downtime Blue/Green**: AWS CodeDeploy smoothly shifts traffic (Canary / Linear 10% every 5 minutes) via dual ALB listeners (Prod on port 80, Test on port 8080).
5. **Automated Rollback**: If CloudWatch detects $\ge 5$ 5XX errors on the target group during traffic shifting, CodeDeploy immediately halts and reverts traffic back to the blue targets.

---

## 📁 Repository Layout

```
.
├── .github/
│   └── workflows/
│       ├── pr-checks.yml           # GitHub Actions: Pre-merge PR diff checks & SonarQube gate
│       └── feature-to-dev-ci.yml   # GitHub Actions: Feature-to-Dev PR validation (SonarQube SAST, >=80% coverage)
├── app/
│   ├── app.go                      # Core Go application logic
│   ├── app_test.go                 # Go unit tests (94.7% statement coverage)
│   ├── main.go                     # Golang HTTP REST bootstrap entrypoint
│   ├── go.mod                      # Go module definition
│   └── Dockerfile                  # Multi-stage, minimal distroless/alpine Go container
├── buildspecs/
│   ├── buildspec-pr.yml            # Pre-merge CI: PR diff secret, lint, and test validation
│   ├── buildspec-security.yml      # Pre-build SAST, secret detection, and config audit
│   ├── buildspec-build.yml         # CI Build (Dev): Secrets, SCA/SAST, >=80% coverage, Docker build & ECR push
│   ├── buildspec-retag-prod.yml    # Prod Promotion (Main): Pulls dev image, re-tags prod-<sha>/latest, pushes to ECR
│   └── buildspec-smoketest.yml     # Post-deploy: Dynamic ALB healthcheck verification
├── terraform/
│   ├── main.tf                     # Provider and backend configuration
│   ├── variables.tf                # Input variables
│   ├── outputs.tf                  # Exported URLs and resource identifiers
│   ├── kms_s3.tf                   # KMS encryption key & S3 artifact bucket
│   ├── iam.tf                      # Least-privilege IAM roles (Pipeline, Build, Deploy, ECS)
│   ├── ecr.tf                      # ECR Docker registry with lifecycle rules
│   ├── vpc_alb_ecs.tf              # Dual-AZ VPC, ALB (Blue/Green Listeners), ECS Fargate
│   ├── codebuild.tf                # CodeBuild security, build, and smoke test projects
│   ├── codebuild_pr.tf             # CodeBuild project & GitHub webhook for PR pre-merge checks
│   ├── codedeploy.tf               # CodeDeploy application and Blue/Green deployment group
│   ├── codepipeline.tf             # Multi-stage AWS CodePipeline definition (feature/production)
│   ├── codepipeline_dev.tf         # Full Dev AWS CodePipeline, Dev ECS service, ALB listeners & CodeDeploy Blue/Green
│   └── terraform.tfvars.example    # Sample configuration parameters
├── appspec.yaml                    # CodeDeploy ECS AppSpec template
├── taskdef.json                    # ECS Task Definition template
└── README.md
```

---

## 🚀 Step-by-Step Deployment Guide

### Prerequisites
1. **AWS CLI v2** configured with administrative permissions.
2. **Terraform** ($\ge$ v1.5.0).
3. **GitHub Account** containing your repository.

---

### Step 1: Create AWS CodeStar Connection to GitHub

AWS CodePipeline uses AWS CodeStar Connections to securely connect to GitHub via OAuth:

1. In the **AWS Management Console**, navigate to **Developer Tools $\rightarrow$ Settings $\rightarrow$ Connections**.
2. Click **Create connection**, select **GitHub**, and assign a connection name (e.g. `github-pipeline-conn`).
3. Click **Connect to GitHub** and authorize the AWS Connector for GitHub app.
4. Copy the generated **Connection ARN** (e.g. `arn:aws:codestar-connections:us-east-1:123456789012:connection/...`).

---

### Step 2: Configure Terraform Variables

Navigate into the `terraform/` directory:

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars` with your specifics:

```hcl
aws_region              = "us-east-1"
project_name            = "enterprise-ecs-ci-cd"
environment             = "production"
github_repository       = "your-username/your-repo-name"
github_branch           = "main"
codestar_connection_arn = "arn:aws:codestar-connections:us-east-1:123456789012:connection/YOUR-CONNECTION-ID"
container_port          = 8080
deployment_config_name  = "CodeDeployDefault.ECSLinear10PercentEvery5Minutes"
```

---

### Step 3: Initialize and Apply Infrastructure

```bash
# Initialize Terraform
terraform init

# Review execution plan
terraform plan

# Provision AWS resources
terraform apply -auto-approve
```

Once provisioning completes, note the outputs:
- **`codepipeline_name`**: Name of the pipeline in AWS.
- **`alb_production_dns`**: Live URL on port 80.
- **`alb_test_dns`**: Pre-release preview URL on port 8080.
- **`ecr_repository_url`**: ECR image repository.

---

### Step 4: Push Repository to GitHub

Ensure all files (`app/`, `buildspecs/`, `appspec.yaml`, `taskdef.json`, and `terraform/`) are committed and pushed to your configured GitHub repository and branch:

```bash
git init
git add .
git commit -m "feat: complete ECS CI/CD pipeline infrastructure and app"
git branch -M main
git remote add origin https://github.com/your-username/your-repo-name.git
git push -u origin main
```

---

### Step 5: Pull Request Validation Pipeline & Branch Protection

When a developer opens or updates a Pull Request targeting `feature/*` or `main`, the PR Validation Pipeline enforces the following 4 automated quality gates:

1. **Lint + Unit Tests $\rightarrow$ Coverage Report**:
   - `golangci-lint` executes code smell and formatting checks across all modified Go code.
   - `go test -v -race -coverprofile=coverage.out -covermode=atomic` executes unit tests and generates the coverage report.
2. **SonarQube Gate (SAST + 80% Coverage)**:
   - Evaluates static code security (0 vulnerabilities / 0 security hotspots).
   - Enforces a mandatory **$\ge 80\%$ test coverage quality gate** before allowing merges.
3. **Gitleaks Secrets + Dependency Scan (SCA)**:
   - **Gitleaks**: Deep git commit scan analyzing entropy and 150+ credential patterns with `--redact`.
   - **SCA (Software Composition Analysis)**: `govulncheck` and `trivy` scan third-party dependencies for known CVEs.
4. **Peer Approval Required to Merge**:
   - Enforced via GitHub Branch Protection and `.github/CODEOWNERS`.
   - Pull requests require $\ge 1$ approved peer review from designated code owners before the GitHub merge button unlocks.

---

### Step 6: CodePipeline Trigger & Blue/Green Traffic Shifting

1. **Automated Trigger on Push / Merge to `feature`**:
   - Whenever code is pushed or a PR is merged into the `feature` branch, AWS CodeStar connection instantly triggers **AWS CodePipeline**.
2. **Security & Quality Scan (Stage 2)**:
   - CodeBuild runs Gitleaks, Gosec, and Trivy to verify code safety.
3. **Build & Package with Caching (Stage 3)**:
   - CodeBuild compiles the application and runs tests.
   - **Acceleration Caching**: Utilizes `LOCAL_DOCKER_LAYER_CACHE` and package cache (`/root/go/pkg/mod/**/*`, `/root/.cache/go-build/**/*`).
   - Builds the minimal Go container image, scans for vulnerabilities, and **pushes directly to Amazon ECR**.
   - Emits `imageDetail.json` and ECS task definition artifacts.
4. **Production Approval Gate (Stage 4)**:
   - Pipeline pauses at the manual approval gate with change details and scan summaries.
5. **ECS Blue/Green Zero-Downtime Deployment (Stage 5)**:
   - CodeDeploy shifts traffic (10% every 5 minutes) via dual ALB listeners (Prod on port 80, Test on port 8080).
   - If CloudWatch detects $\ge 5$ 5XX errors on the target group, traffic automatically rolls back to the Blue targets.
6. **Post-Deployment Smoke Verification (Stage 6)**:
   - Automated curl probe verifies that the live ALB endpoint returns HTTP 200.

---

## 🧹 Teardown

To destroy all provisioned AWS resources and avoid ongoing charges:

```bash
cd terraform
terraform destroy -auto-approve
```
