output "ecr_repository_url" {
  value = module.security.ecr_repository_url
}

# output "github_actions_role_arn" {
#   value = module.security.github_actions_role_arn
# }

output "ecs_task_execution_role_arn" {
  value = module.security.ecs_task_execution_role_arn
}

output "ecs_task_role_arn" {
  value = module.security.ecs_task_role_arn
}

output "db_password_parameter_arn" {
  value = module.security.db_password_parameter_arn
}

output "api_key_parameter_arn" {
  value = module.security.api_key_parameter_arn
}

output "alb_dns_name" {
  value = module.networking.alb_dns_name
}

output "alb_service_url" {
  value = "http://${module.networking.alb_dns_name}:${var.alb_port}"
}

output "ecs_cluster_name" {
  value = module.ecs.ecs_cluster_name
}

output "ecs_service_name" {
  value = module.ecs.ecs_service_name
}

output "codedeploy_app_name" {
  value = module.ecs.codedeploy_app_name
}

output "codedeploy_deployment_group_name" {
  value = module.ecs.codedeploy_deployment_group_name
}

output "ecs_https_url" {
  value = var.enable_dns ? "https://${module.dns[0].fqdn}" : null
}

output "acm_certificate_arn" {
  value = var.enable_dns ? module.dns[0].acm_certificate_arn : null
}

# output "sonarqube_url" {
#   value = var.enable_sonarqube ? "http://${module.networking.alb_dns_name}:${var.sonarqube_alb_port}" : null
# }
