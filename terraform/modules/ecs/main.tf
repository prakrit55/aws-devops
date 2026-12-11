# -----------------------------------------------------------------------------
# Environment Amazon ECS Cluster & Log Group
# -----------------------------------------------------------------------------
resource "aws_ecs_cluster" "main" {
  name = "${var.project_name}-${var.environment}-cluster"

  setting {
    name  = "containerInsights"
    value = "enabled"
  }
}

resource "aws_cloudwatch_log_group" "ecs_logs" {
  name              = "/ecs/${var.project_name}-${var.environment}-app"
  retention_in_days = 14
}

locals {
  is_blue_green = contains(["prod", "main"], lower(var.environment))
}

# -----------------------------------------------------------------------------
# ECS Task Definition & Secrets Manager Access
# -----------------------------------------------------------------------------
resource "aws_ecs_task_definition" "app" {
  family                   = "${var.project_name}-${var.environment}-task-def"
  network_mode             = var.network_mode
  requires_compatibilities = var.requires_compatibilities
  cpu                      = var.task_cpu
  memory                   = var.task_memory
  execution_role_arn       = var.ecs_task_execution_role_arn
  task_role_arn            = var.ecs_task_role_arn

  container_definitions = jsonencode([
    {
      name      = "app-container"
      image     = "public.ecr.aws/nginx/nginx:alpine"
      essential = true
      command = [
        "/bin/sh",
        "-c",
        "printf 'server { listen ${var.container_port}; default_type text/html; location /health { default_type text/plain; return 200 \"ok\"; } location / { return 200 \"<h1>ECS Bootstrap Ready</h1>\"; } }\n' > /etc/nginx/conf.d/default.conf && exec nginx -g 'daemon off;'"
      ]
      portMappings = [
        {
          containerPort = var.container_port
          hostPort      = var.container_port
          protocol      = "tcp"
        }
      ]
      environment = [
        {
          name  = "ENVIRONMENT"
          value = var.container_environment
        }
      ]
      secrets = var.db_password_parameter_arn != "" && var.api_key_parameter_arn != "" ? [
        {
          name      = "DB_PASSWORD"
          valueFrom = var.db_password_parameter_arn
        },
        {
          name      = "API_KEY"
          valueFrom = var.api_key_parameter_arn
        }
      ] : []
      logConfiguration = {
        logDriver = "awslogs"
        options = {
          awslogs-group         = aws_cloudwatch_log_group.ecs_logs.name
          awslogs-region        = var.aws_region
          awslogs-stream-prefix = "ecs-${var.environment}"
        }
      }
    }
  ])
}

# -----------------------------------------------------------------------------
# Target Groups & ALB Listeners (Used by CodeDeploy for Dev & Prod)
# -----------------------------------------------------------------------------
resource "aws_lb_target_group" "primary" {
  name        = "${var.project_name}-${var.environment}-tg"
  port        = var.container_port
  protocol    = "HTTP"
  vpc_id      = var.vpc_id
  target_type = "ip"

  health_check {
    path                = "/health"
    healthy_threshold   = 2
    unhealthy_threshold = 3
    timeout             = 5
    interval            = 15
    matcher             = "200"
  }
}

resource "aws_lb_target_group" "green" {
  count = local.is_blue_green ? 1 : 0

  name        = "${var.project_name}-${var.environment}-tg-green"
  port        = var.container_port
  protocol    = "HTTP"
  vpc_id      = var.vpc_id
  target_type = "ip"

  health_check {
    path                = "/health"
    healthy_threshold   = 2
    unhealthy_threshold = 3
    timeout             = 5
    interval            = 15
    matcher             = "200"
  }
}

resource "aws_lb_listener" "primary" {
  load_balancer_arn = var.alb_arn
  port              = var.alb_port
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.primary.arn
  }

  lifecycle {
    ignore_changes = [default_action]
  }
}

resource "aws_lb_listener" "https" {
  load_balancer_arn = var.alb_arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-2021-06"
  certificate_arn   = var.acm_certificate_arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.primary.arn
  }

  lifecycle {
    ignore_changes = [default_action]
  }
}

resource "aws_lb_listener" "test_listener" {
  count = local.is_blue_green ? 1 : 0

  load_balancer_arn = var.alb_arn
  port              = var.alb_test_port
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.green[0].arn
  }

  lifecycle {
    ignore_changes = [default_action]
  }
}

# -----------------------------------------------------------------------------
# ECS Service (Rolling for Dev, CodeDeploy Blue/Green for Prod)
# -----------------------------------------------------------------------------
resource "aws_ecs_service" "service" {
  name                               = "${var.project_name}-${var.environment}-service"
  cluster                            = aws_ecs_cluster.main.id
  task_definition                    = aws_ecs_task_definition.app.arn
  desired_count                      = var.desired_count
  launch_type                        = "FARGATE"
  enable_execute_command             = true
  deployment_minimum_healthy_percent = local.is_blue_green ? null : 50
  deployment_maximum_percent         = local.is_blue_green ? null : 200

  network_configuration {
    subnets          = var.public_subnet_ids
    security_groups  = [var.ecs_tasks_sg_id]
    assign_public_ip = true
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.primary.arn
    container_name   = "app-container"
    container_port   = var.container_port
  }

  deployment_controller {
    type = local.is_blue_green ? "CODE_DEPLOY" : "ECS"
  }

  dynamic "deployment_circuit_breaker" {
    for_each = local.is_blue_green ? [] : [1]

    content {
      enable   = true
      rollback = true
    }
  }

  depends_on = [
    aws_lb_listener.primary,
    aws_lb_listener.https,
    aws_lb_listener.test_listener
  ]

  lifecycle {
    ignore_changes = [
      task_definition,
      load_balancer
    ]
  }
}

resource "aws_codedeploy_app" "ecs_app" {
  count = local.is_blue_green ? 1 : 0

  compute_platform = "ECS"
  name             = "${var.project_name}-${var.environment}-ecs-app"
}

resource "aws_cloudwatch_metric_alarm" "alb_5xx_errors" {
  count = local.is_blue_green ? 1 : 0

  alarm_name          = "${var.project_name}-${var.environment}-alb-high-5xx"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "HTTPCode_Target_5XX_Count"
  namespace           = "AWS/ApplicationELB"
  period              = 60
  statistic           = "Sum"
  threshold           = 5
  alarm_description   = "Rollback deployment if target group produces >= 5 5XX errors in 1 minute"

  dimensions = {
    LoadBalancer = var.alb_arn_suffix
  }
}

resource "aws_codedeploy_deployment_group" "ecs_dg" {
  count = local.is_blue_green ? 1 : 0

  app_name               = aws_codedeploy_app.ecs_app[0].name
  deployment_group_name  = "${var.project_name}-${var.environment}-ecs-dg"
  service_role_arn       = var.codedeploy_role_arn
  deployment_config_name = var.deployment_config_name

  deployment_style {
    deployment_option = "WITH_TRAFFIC_CONTROL"
    deployment_type   = "BLUE_GREEN"
  }

  auto_rollback_configuration {
    enabled = true
    events  = ["DEPLOYMENT_FAILURE", "DEPLOYMENT_STOP_ON_ALARM"]
  }

  alarm_configuration {
    alarms  = [aws_cloudwatch_metric_alarm.alb_5xx_errors[0].alarm_name]
    enabled = true
  }

  blue_green_deployment_config {
    deployment_ready_option {
      action_on_timeout    = "STOP_DEPLOYMENT"
      wait_time_in_minutes = 60
    }

    terminate_blue_instances_on_deployment_success {
      action                           = var.blue_termination_action
      termination_wait_time_in_minutes = var.blue_termination_action == "TERMINATE" ? var.blue_termination_wait_minutes : null
    }
  }

  ecs_service {
    cluster_name = aws_ecs_cluster.main.name
    service_name = aws_ecs_service.service.name
  }

  load_balancer_info {
    target_group_pair_info {
      prod_traffic_route {
        listener_arns = [aws_lb_listener.https.arn]
      }

      test_traffic_route {
        listener_arns = [aws_lb_listener.test_listener[0].arn]
      }

      target_group {
        name = aws_lb_target_group.primary.name
      }

      target_group {
        name = aws_lb_target_group.green[0].name
      }
    }
  }
}
