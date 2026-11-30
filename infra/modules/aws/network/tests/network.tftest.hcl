mock_provider "aws" {}

variables {
  name         = "lab"
  azs          = ["us-west-2a", "us-west-2b", "us-west-2c"]
  cluster_name = "lab"
}

run "one_subnet_pair_per_az_and_one_shared_nat" {
  command = plan

  assert {
    condition     = length(aws_subnet.private) == 3 && length(aws_subnet.public) == 3
    error_message = "Expected one public and one private subnet per AZ."
  }

  assert {
    condition     = length(aws_nat_gateway.this) == 1
    error_message = "single_nat_gateway=true should create exactly one NAT gateway."
  }
}

run "nat_per_az_when_requested" {
  command = plan

  variables {
    single_nat_gateway = false
  }

  assert {
    condition     = length(aws_nat_gateway.this) == 3
    error_message = "single_nat_gateway=false should create one NAT gateway per AZ."
  }
}

run "private_subnets_are_not_public" {
  command = plan

  assert {
    condition     = alltrue([for s in aws_subnet.private : s.map_public_ip_on_launch == false])
    error_message = "Private subnets must not assign public IPs."
  }
}

run "rejects_a_single_az" {
  command = plan

  variables {
    azs = ["us-west-2a"]
  }

  expect_failures = [var.azs]
}
