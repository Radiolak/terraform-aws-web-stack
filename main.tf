resource "aws_security_group" "alb" {
  #checkov:skip=CKV_AWS_260:Site public, seul l ALB est ouvert sur le port 80
  #checkov:skip=CKV_AWS_382:Restriction possible mais non faite
  description = "ALB public"
  name        = "${var.project}-${var.environment}-alb"
  vpc_id      = var.vpc_id

  ingress {
    description = "HTTP depuis Internet"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "Sortie vers Internet, non restreinte"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "web" {
  #checkov:skip=CKV_AWS_382:Paquets et API AWS necessaires au demarrage
  description = "Instances web"
  name        = "${var.project}-${var.environment}-web"
  vpc_id      = var.vpc_id

  ingress {
    description     = "HTTP depuis le load balancer uniquement"
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }

  egress {
    description = "Sortie vers Internet, non restreinte"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_launch_template" "web" {
  name_prefix   = "${var.project}-${var.environment}-"
  image_id      = var.ami_id
  instance_type = var.instance_type

  vpc_security_group_ids = [aws_security_group.web.id]

  user_data = base64encode(templatefile("${path.module}/bootstrap.sh", {
    project     = var.project
    environment = var.environment
    aws_region  = var.aws_region
  }))

  iam_instance_profile {
    name = var.instance_profile_name
  }

  metadata_options {
    http_tokens = "required" # IMDSv2
  }

  tag_specifications {
    resource_type = "instance"
    tags          = { Name = "${var.project}-${var.environment}-web" }
  }
}

resource "aws_lb" "web" {
  #checkov:skip=CKV_AWS_150:La protection bloquerait terraform destroy
  #checkov:skip=CKV_AWS_91:Logs d acces hors perimetre
  #checkov:skip=CKV2_AWS_28:WAF hors perimetre
  #checkov:skip=CKV2_AWS_20:Pas de certificat ni de domaine dans le lab
  name               = "${var.project}-${var.environment}"
  load_balancer_type = "application"
  subnets            = var.subnet_ids
  security_groups    = [aws_security_group.alb.id]

  drop_invalid_header_fields = true
}

resource "aws_lb_target_group" "web" {
  #checkov:skip=CKV_AWS_378:HTTP assume, HTTPS hors perimetre
  name                 = "${var.project}-${var.environment}-web"
  port                 = 80
  protocol             = "HTTP"
  vpc_id               = var.vpc_id
  deregistration_delay = 30

  health_check {
    path    = "/"
    matcher = "200"
  }
}

resource "aws_lb_listener" "http" {
  #checkov:skip=CKV_AWS_2:Pas de certificat ni de domaine dans le lab
  #checkov:skip=CKV_AWS_103:Pas de certificat ni de domaine dans le lab
  load_balancer_arn = aws_lb.web.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.web.arn
  }
}

resource "aws_autoscaling_group" "web" {
  name_prefix         = "${var.project}-${var.environment}-web-"
  min_size            = 2
  max_size            = 4
  desired_capacity    = 2
  vpc_zone_identifier = var.subnet_ids
  target_group_arns   = [aws_lb_target_group.web.arn]
  health_check_type   = "ELB"

  wait_for_elb_capacity     = 2
  wait_for_capacity_timeout = "15m"

  launch_template {
    id      = aws_launch_template.web.id
    version = aws_launch_template.web.latest_version
  }

  lifecycle {
    create_before_destroy = true
    replace_triggered_by  = [aws_launch_template.web.latest_version]
  }

  tag {
    key                 = "Name"
    value               = "${var.project}-${var.environment}-web"
    propagate_at_launch = true
  }
}
