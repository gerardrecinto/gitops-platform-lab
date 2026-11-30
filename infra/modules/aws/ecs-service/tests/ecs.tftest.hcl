mock_provider "aws" {
  mock_data "aws_partition" {
    defaults = {
      partition = "aws"
    }
  }

  mock_resource "aws_iam_role" {
    defaults = {
      arn = "arn:aws:iam::123456789012:role/mock"
    }
  }
}

variables {
  name               = "orders-edge"
  vpc_id             = "vpc-0123456789abcdef0"
  private_subnet_ids = ["subnet-aaa", "subnet-bbb"]
  image              = "123456789012.dkr.ecr.us-west-2.amazonaws.com/orders-edge:1.0.0"
  ingress_cidrs      = ["10.20.0.0/16"]
}

run "deploys_roll_back_on_failure" {
  command = plan

  assert {
    condition     = aws_ecs_service.this.deployment_circuit_breaker[0].enable && aws_ecs_service.this.deployment_circuit_breaker[0].rollback
    error_message = "Circuit breaker with rollback must be on."
  }
}

run "tasks_have_no_public_ip_and_a_read_only_root" {
  command = plan

  assert {
    condition     = aws_ecs_service.this.network_configuration[0].assign_public_ip == false
    error_message = "Tasks must not get public IPs."
  }

  assert {
    condition     = strcontains(aws_ecs_task_definition.this.container_definitions, "\"readonlyRootFilesystem\":true")
    error_message = "Root filesystem must be read-only."
  }
}

run "rejects_latest_tag" {
  command = plan

  variables {
    image = "123456789012.dkr.ecr.us-west-2.amazonaws.com/orders-edge:latest"
  }

  expect_failures = [var.image]
}

run "rejects_untagged_image" {
  command = plan

  variables {
    image = "orders-edge"
  }

  expect_failures = [var.image]
}
