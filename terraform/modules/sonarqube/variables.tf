variable "project_name" {
  description = "Name prefix for SonarQube resources"
  type        = string
}

variable "vpc_id" {
  description = "VPC ID where SonarQube EC2 and target group are created"
  type        = string
}

variable "public_subnet_id" {
  description = "Public subnet ID for the SonarQube EC2 instance"
  type        = string
}

variable "alb_arn" {
  description = "ARN of the Application Load Balancer"
  type        = string
}

variable "alb_sg_id" {
  description = "Security group ID of the Application Load Balancer"
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type for SonarQube (t3.medium or larger recommended)"
  type        = string
  default     = "t3.medium"
}

variable "sonarqube_alb_port" {
  description = "ALB listener port for SonarQube"
  type        = number
  default     = 9000
}

variable "sonarqube_container_port" {
  description = "Port exposed by SonarQube on the EC2 instance"
  type        = number
  default     = 9000
}
