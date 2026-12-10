output "ecs_cluster_id" {
  value = aws_ecs_cluster.main.id
}

output "ecs_cluster_name" {
  value = aws_ecs_cluster.main.name
}

output "ecs_log_group_name" {
  value = aws_cloudwatch_log_group.ecs_logs.name
}

output "ecs_service_name" {
  value = aws_ecs_service.service.name
}

output "codedeploy_app_name" {
  value = try(aws_codedeploy_app.ecs_app[0].name, "")
}

output "codedeploy_deployment_group_name" {
  value = try(aws_codedeploy_deployment_group.ecs_dg[0].deployment_group_name, "")
}
