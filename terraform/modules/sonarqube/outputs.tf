output "instance_id" {
  value = aws_instance.sonarqube.id
}

output "public_ip" {
  value = aws_instance.sonarqube.public_ip
}

output "target_group_arn" {
  value = aws_lb_target_group.sonarqube.arn
}

output "security_group_id" {
  value = aws_security_group.sonarqube_sg.id
}
