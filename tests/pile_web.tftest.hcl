# Pas besoin de compte AWS : le provider est simule.
# Les valeurs par defaut evitent les erreurs de format (ARN, id lt-) au moment de l'apply.
mock_provider "aws" {
  mock_resource "aws_lb" {
    defaults = {
      arn = "arn:aws:elasticloadbalancing:us-east-1:123456789012:loadbalancer/app/novasphere-dev/0123456789abcdef"
    }
  }

  mock_resource "aws_lb_target_group" {
    defaults = {
      arn = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/novasphere-dev-web/0123456789abcdef"
    }
  }

  mock_resource "aws_launch_template" {
    defaults = {
      id = "lt-0123456789abcdef0"
    }
  }
}

variables {
  environment = "dev"
  vpc_id      = "vpc-0123456789abcdef0"
  subnet_ids  = ["subnet-0aaaaaaaaaaaaaaaa", "subnet-0bbbbbbbbbbbbbbbb"]
  ami_id      = "ami-0123456789abcdef0"
}

run "imdsv2_obligatoire" {
  command = plan

  assert {
    condition     = aws_launch_template.web.metadata_options[0].http_tokens == "required"
    error_message = "Les instances doivent imposer IMDSv2 (http_tokens = required)."
  }
}

run "web_accessible_depuis_alb_seulement" {
  command = apply

  assert {
    condition = alltrue([
      for r in aws_security_group.web.ingress :
      length(coalesce(r.cidr_blocks, [])) == 0 && r.security_groups == toset([aws_security_group.alb.id])
    ])
    error_message = "Le SG web ne doit accepter que le trafic venant du SG de l'ALB."
  }
}

run "deux_instances_minimum" {
  command = plan

  assert {
    condition     = aws_autoscaling_group.web.min_size >= 2 && aws_autoscaling_group.web.desired_capacity >= 2
    error_message = "L'ASG doit garder au moins 2 instances."
  }
}

run "environnement_invalide" {
  command = plan

  variables {
    environment = "staging"
  }

  expect_failures = [var.environment]
}

run "un_seul_subnet_refuse" {
  command = plan

  variables {
    subnet_ids = ["subnet-0aaaaaaaaaaaaaaaa"]
  }

  expect_failures = [var.subnet_ids]
}
