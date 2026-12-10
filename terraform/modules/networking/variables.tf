variable "project_name" {
  description = "Name prefix for all resources"
  type        = string
}

variable "vpc_id" {
  description = "Existing VPC ID created externally"
  type        = string
}

variable "internet_gateway_id" {
  description = "Existing Internet Gateway ID attached to the VPC (auto-discovered from vpc_id if empty)"
  type        = string
  default     = ""
}

variable "public_subnet_cidrs" {
  description = "CIDR blocks for the two public subnets (auto-derived from VPC CIDR if empty)"
  type        = list(string)
  default     = []
}

variable "container_port" {
  description = "Port exposed by the application container"
  type        = number
}

variable "enable_sonarqube" {
  description = "Whether to allow SonarQube traffic on the ALB security group"
  type        = bool
  default     = false
}

variable "sonarqube_alb_port" {
  description = "ALB listener port for SonarQube"
  type        = number
  default     = 9000
}
