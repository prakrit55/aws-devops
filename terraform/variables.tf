variable "aws_region" {
  description = "AWS region for resources"
  type        = string
}

variable "project_name" {
  description = "Name prefix for all resources"
  type        = string
}

variable "environment" {
  description = "Target environment name (dev or prod)"
  type        = string
}

variable "github_repository" {
  description = "GitHub repository in 'owner/repo' format"
  type        = string
}

variable "container_port" {
  description = "Port exposed by the application container"
  type        = number
  default     = 8080
}

variable "ecr_repository_name" {
  description = "Name of the manually created ECR repository (defaults to <project_name>-repo if empty)"
  type        = string
  default     = ""
}

variable "create_oidc_provider" {
  description = "Create the GitHub OIDC provider (true for first env, false for others)"
  type        = bool
  default     = true
}

variable "deployment_config_name" {
  description = "CodeDeploy Blue/Green deployment strategy (used when environment is prod/main)"
  type        = string
  default     = "CodeDeployDefault.ECSLinear10PercentEvery3Minutes"
}

variable "blue_termination_action" {
  description = "CodeDeploy action for original Blue task set after cutover (TERMINATE or KEEP_ALIVE)"
  type        = string
  default     = "TERMINATE"
}

variable "blue_termination_wait_minutes" {
  description = "Minutes to wait before terminating original Blue task set (0-2880; click 'Terminate original task set' in CodeDeploy anytime)"
  type        = number
  default     = 1440
}

# -----------------------------------------------------------------------------
# Existing VPC & Internet Gateway Inputs
# -----------------------------------------------------------------------------
variable "vpc_id" {
  description = "Existing VPC ID created externally"
  type        = string
  default     = "vpc-048ba1bc4b6c6e43c"
}

variable "internet_gateway_id" {
  description = "Existing Internet Gateway ID attached to the VPC (auto-discovered if empty)"
  type        = string
  default     = "igw-0fa5d87c44372663f"
}

variable "public_subnet_cidrs" {
  description = "CIDR blocks for public subnets (auto-derived from VPC CIDR if empty)"
  type        = list(string)
  default     = []
}

# -----------------------------------------------------------------------------
# ECS Task, Scaling & ALB Ports
# -----------------------------------------------------------------------------
variable "network_mode" {
  description = "Docker networking mode for the ECS task definition"
  type        = string
  default     = "awsvpc"
}

variable "requires_compatibilities" {
  description = "Launch types required by the ECS task definition"
  type        = list(string)
  default     = ["FARGATE"]
}

variable "task_cpu" {
  description = "CPU units for the ECS task definition"
  type        = string
  default     = "256"
}

variable "task_memory" {
  description = "Memory (MiB) for the ECS task definition"
  type        = string
  default     = "512"
}

variable "desired_count" {
  description = "Desired number of ECS tasks"
  type        = number
  default     = 1
}

variable "alb_port" {
  description = "Primary ALB listener port (8081 for dev, 80 for prod)"
  type        = number
  default     = 8081
}

variable "alb_test_port" {
  description = "Test ALB listener port for Prod CodeDeploy Blue/Green"
  type        = number
  default     = 8080
}

variable "container_environment" {
  description = "ENVIRONMENT env var injected into container (development or production)"
  type        = string
  default     = "development"
}

variable "ssm_parameter_prefix" {
  description = "Optional custom prefix for SSM Parameter Store parameters"
  type        = string
  default     = ""
}

variable "enable_sonarqube" {
  description = "Whether to provision the SonarQube EC2 instance and ALB listener"
  type        = bool
  default     = false
}

variable "sonarqube_instance_type" {
  description = "EC2 instance type for SonarQube"
  type        = string
  default     = "t3.medium"
}

variable "sonarqube_alb_port" {
  description = "ALB listener port for SonarQube"
  type        = number
  default     = 9000
}

variable "enable_dns" {
  description = "Whether to create Route 53 DNS record and ACM certificate for the ECS ALB"
  type        = bool
  default     = true
}

variable "domain_name" {
  description = "Root Route 53 hosted zone domain name"
  type        = string
  default     = "prakriti.website"
}

variable "route53_zone_id" {
  description = "Existing Route 53 Hosted Zone ID"
  type        = string
  default     = "Z03224501HRYWV0VD0DNE"
}

variable "subdomain" {
  description = "Subdomain prefix for the environment (e.g., dev; leave empty for root domain)"
  type        = string
  default     = ""
}
