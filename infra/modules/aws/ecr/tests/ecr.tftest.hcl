mock_provider "aws" {}

variables {
  name = "orders-edge"
}

run "tags_are_immutable_and_images_scanned_and_encrypted" {
  command = plan

  assert {
    condition     = aws_ecr_repository.this.image_tag_mutability == "IMMUTABLE"
    error_message = "Tags must be immutable."
  }

  assert {
    condition     = aws_ecr_repository.this.image_scanning_configuration[0].scan_on_push
    error_message = "Scan on push must be on."
  }

  assert {
    condition     = one(aws_ecr_repository.this.encryption_configuration).encryption_type == "KMS"
    error_message = "Use a KMS key."
  }
}

run "no_pull_policy_unless_asked" {
  command = plan

  assert {
    condition     = length(aws_ecr_repository_policy.pull) == 0
    error_message = "No repository policy without principals."
  }
}

run "pull_policy_when_principals_given" {
  command = plan

  variables {
    pull_principal_arns = ["arn:aws:iam::123456789012:role/exec"]
  }

  assert {
    condition     = length(aws_ecr_repository_policy.pull) == 1
    error_message = "Expected one pull policy."
  }
}
