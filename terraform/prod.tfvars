aws_region                    = "us-east-1"
project_name                  = "enterprise"
environment                   = "prod"
github_repository             = "your-github-org/your-repo-name"
container_port                = 8080
deployment_config_name        = "CodeDeployDefault.ECSAllAtOnce" # Fast Blue/Green cutover (or ECSCanary10Percent5Minutes / ECSLinear10PercentEvery1Minutes)
blue_termination_action       = "TERMINATE"                      # Or "KEEP_ALIVE" to never auto-delete Blue
blue_termination_wait_minutes = 1440                             # Wait 24h (click "Terminate original task set" in CodeDeploy whenever ready)
ecr_repository_name           = "enterprise-repo"                # Manually created ECR repository
create_oidc_provider          = false                            # Reuses the GitHub OIDC provider created in dev

# Existing VPC & IGW
vpc_id              = "vpc-048ba1bc4b6c6e43c"
internet_gateway_id = "igw-0fa5d87c44372663f"
public_subnet_cidrs = ["10.0.3.0/24", "10.0.4.0/24"]

# ECS (CodeDeploy Blue/Green)
desired_count            = 2
network_mode             = "awsvpc"
requires_compatibilities = ["FARGATE"]
task_cpu                 = "256"
task_memory              = "512"
alb_port                 = 80
alb_test_port            = 8080
container_environment    = "production"

# SSM Parameter Store
ssm_parameter_prefix = "/enterprise/prod"

# SonarQube (provisioned in dev only)
enable_sonarqube = false

# Route 53 DNS & ACM
enable_dns      = true
domain_name     = "prakriti.website"
route53_zone_id = "Z03224501HRYWV0VD0DNE"
subdomain       = ""
