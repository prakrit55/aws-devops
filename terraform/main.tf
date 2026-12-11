terraform {
  required_version = ">= 1.5.0"

  backend "s3" {
    bucket       = "enterprise-terraform-state-271643857832"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.40"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "Terraform"
    }
  }
}

# -----------------------------------------------------------------------------
# Security Module (Single Shared ECR, Per-Env IAM, GitHub OIDC & SSM Params)
# -----------------------------------------------------------------------------
module "security" {
  source = "./modules/security"

  project_name         = var.project_name
  environment          = var.environment
  github_repository    = var.github_repository
  ssm_parameter_prefix = var.ssm_parameter_prefix
  ecr_repository_name  = var.ecr_repository_name
  # create_oidc_provider = var.create_oidc_provider
}

# -----------------------------------------------------------------------------
# Networking Module (Subnets, Route Table, Security Groups & ALB in Existing VPC)
# -----------------------------------------------------------------------------
module "networking" {
  source = "./modules/networking"

  project_name        = "${var.project_name}-${var.environment}"
  vpc_id              = var.vpc_id
  internet_gateway_id = var.internet_gateway_id
  public_subnet_cidrs = var.public_subnet_cidrs
  container_port      = var.container_port
  enable_sonarqube    = var.enable_sonarqube
  sonarqube_alb_port  = var.sonarqube_alb_port
}

# -----------------------------------------------------------------------------
# ECS Module (Rolling for Dev, CodeDeploy Blue/Green for Prod)
# -----------------------------------------------------------------------------
module "ecs" {
  source = "./modules/ecs"

  project_name                  = var.project_name
  environment                   = var.environment
  aws_region                    = var.aws_region
  container_port                = var.container_port
  deployment_config_name        = var.deployment_config_name
  vpc_id                        = module.networking.vpc_id
  public_subnet_ids             = module.networking.public_subnet_ids
  alb_arn                       = module.networking.alb_arn
  alb_arn_suffix                = module.networking.alb_arn_suffix
  ecs_tasks_sg_id               = module.networking.ecs_tasks_sg_id
  ecs_task_execution_role_arn   = module.security.ecs_task_execution_role_arn
  ecs_task_execution_role_name  = module.security.ecs_task_execution_role_name
  ecs_task_role_arn             = module.security.ecs_task_role_arn
  codedeploy_role_arn           = module.security.codedeploy_role_arn
  desired_count                 = var.desired_count
  network_mode                  = var.network_mode
  requires_compatibilities      = var.requires_compatibilities
  task_cpu                      = var.task_cpu
  task_memory                   = var.task_memory
  alb_port                      = var.alb_port
  alb_test_port                 = var.alb_test_port
  container_environment         = var.container_environment
  db_password_parameter_arn     = module.security.db_password_parameter_arn
  api_key_parameter_arn         = module.security.api_key_parameter_arn
  acm_certificate_arn           = var.enable_dns ? module.dns[0].acm_certificate_arn : ""
  blue_termination_action       = var.blue_termination_action
  blue_termination_wait_minutes = var.blue_termination_wait_minutes
}

# -----------------------------------------------------------------------------
# Route 53 DNS & ACM Certificate (dev.prakriti.website / prod.prakriti.website)
# -----------------------------------------------------------------------------
module "dns" {
  count  = var.enable_dns ? 1 : 0
  source = "./modules/dns"

  domain_name     = var.domain_name
  route53_zone_id = var.route53_zone_id
  subdomain       = var.subdomain
  alb_dns_name    = module.networking.alb_dns_name
  alb_zone_id     = module.networking.alb_zone_id
}

# -----------------------------------------------------------------------------
# SonarQube EC2 Instance (Exposed via ALB)
# -----------------------------------------------------------------------------
# module "sonarqube" {
#   count  = var.enable_sonarqube ? 1 : 0
#   source = "./modules/sonarqube"

#   project_name       = "${var.project_name}-${var.environment}"
#   vpc_id             = module.networking.vpc_id
#   public_subnet_id   = module.networking.public_subnet_ids[0]
#   alb_arn            = module.networking.alb_arn
#   alb_sg_id          = module.networking.alb_sg_id
#   instance_type      = var.sonarqube_instance_type
#   sonarqube_alb_port = var.sonarqube_alb_port
# }
