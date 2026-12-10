data "aws_ami" "amazon_linux_2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023*-x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# -----------------------------------------------------------------------------
# Security Group (Allows traffic only from the ALB)
# -----------------------------------------------------------------------------
resource "aws_security_group" "sonarqube_sg" {
  name        = "${var.project_name}-sonarqube-sg"
  description = "Allow SonarQube traffic from ALB only"
  vpc_id      = var.vpc_id

  ingress {
    description     = "SonarQube HTTP from ALB"
    from_port       = var.sonarqube_container_port
    to_port         = var.sonarqube_container_port
    protocol        = "tcp"
    security_groups = [var.alb_sg_id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project_name}-sonarqube-sg"
  }
}

# -----------------------------------------------------------------------------
# SonarQube EC2 Instance (Docker)
# -----------------------------------------------------------------------------
resource "aws_instance" "sonarqube" {
  ami                         = data.aws_ami.amazon_linux_2023.id
  instance_type               = var.instance_type
  subnet_id                   = var.public_subnet_id
  vpc_security_group_ids      = [aws_security_group.sonarqube_sg.id]
  associate_public_ip_address = true

  root_block_device {
    volume_size = 20
    volume_type = "gp3"
  }

  user_data = <<-EOF
    #!/bin/bash
    set -euxo pipefail

    dnf update -y
    dnf install -y docker
    systemctl enable --now docker

    echo "vm.max_map_count=262144" > /etc/sysctl.d/99-sonarqube.conf
    echo "fs.file-max=65536" >> /etc/sysctl.d/99-sonarqube.conf
    sysctl --system

    docker volume create sonarqube_data
    docker volume create sonarqube_logs
    docker volume create sonarqube_extensions

    docker run -d \
      --name sonarqube \
      --restart unless-stopped \
      -p ${var.sonarqube_container_port}:9000 \
      -v sonarqube_data:/opt/sonarqube/data \
      -v sonarqube_logs:/opt/sonarqube/logs \
      -v sonarqube_extensions:/opt/sonarqube/extensions \
      sonarqube:lts-community
  EOF

  tags = {
    Name = "${var.project_name}-sonarqube"
  }
}

# -----------------------------------------------------------------------------
# ALB Target Group, Attachment & Listener
# -----------------------------------------------------------------------------
resource "aws_lb_target_group" "sonarqube" {
  name        = "${substr(var.project_name, 0, 20)}-sonar-tg"
  port        = var.sonarqube_container_port
  protocol    = "HTTP"
  vpc_id      = var.vpc_id
  target_type = "instance"

  health_check {
    path                = "/api/system/status"
    matcher             = "200"
    interval            = 30
    timeout             = 10
    healthy_threshold   = 2
    unhealthy_threshold = 5
  }

  tags = {
    Name = "${var.project_name}-sonarqube-tg"
  }
}

resource "aws_lb_target_group_attachment" "sonarqube" {
  target_group_arn = aws_lb_target_group.sonarqube.arn
  target_id        = aws_instance.sonarqube.id
  port             = var.sonarqube_container_port
}

resource "aws_lb_listener" "sonarqube" {
  load_balancer_arn = var.alb_arn
  port              = var.sonarqube_alb_port
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.sonarqube.arn
  }
}
