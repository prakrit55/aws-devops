variable "project_name" {
  description = "Name prefix for all resources"
  type        = string
}

variable "environment" {
  description = "Target environment name (shared, dev, prod)"
  type        = string
}

variable "aws_region" {
  description = "AWS region for CloudWatch logging"
  type        = string
}

variable "container_port" {
  description = "Port exposed by the application container"
  type        = number
}

variable "deployment_config_name" {
  description = "CodeDeploy Blue/Green deployment routing strategy"
  type        = string
}

variable "vpc_id" {
  description = "VPC ID"
  type        = string
}

variable "public_subnet_ids" {
  description = "Public subnet IDs for ECS tasks"
  type        = list(string)
}

variable "alb_arn" {
  description = "Application Load Balancer ARN"
  type        = string
}

variable "alb_arn_suffix" {
  description = "Application Load Balancer ARN suffix for CloudWatch"
  type        = string
}

variable "ecs_tasks_sg_id" {
  description = "Security Group ID for ECS tasks"
  type        = string
}

variable "ecs_task_execution_role_arn" {
  description = "ECS task execution role ARN"
  type        = string
}

variable "ecs_task_execution_role_name" {
  description = "ECS task execution role name for attaching Secrets Manager IAM policy"
  type        = string
  default     = ""
}

variable "ecs_task_role_arn" {
  description = "ECS task role ARN"
  type        = string
}

variable "codedeploy_role_arn" {
  description = "CodeDeploy IAM role ARN"
  type        = string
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
  description = "Test ALB listener port for Blue/Green deployments"
  type        = number
  default     = 8080
}

variable "acm_certificate_arn" {
  description = "Optional ACM certificate ARN for HTTPS (port 443) ALB listener"
  type        = string
  default     = ""
}

variable "blue_termination_action" {
  description = "CodeDeploy action for original (Blue) task set after cutover (TERMINATE or KEEP_ALIVE)"
  type        = string
  default     = "TERMINATE"
}

variable "blue_termination_wait_minutes" {
  description = "Minutes to wait before terminating original (Blue) task set when action is TERMINATE (0-2880)"
  type        = number
  default     = 1440
}

variable "container_environment" {
  description = "ENVIRONMENT env var injected into container (development or production)"
  type        = string
  default     = "development"
}

variable "db_password_parameter_arn" {
  description = "SSM Parameter Store ARN for DB_PASSWORD"
  type        = string
  default     = ""
}

variable "api_key_parameter_arn" {
  description = "SSM Parameter Store ARN for API_KEY"
  type        = string
  default     = ""
}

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
