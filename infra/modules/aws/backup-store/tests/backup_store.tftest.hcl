mock_provider "aws" {}

variables {
  bucket_name       = "lab-orders-db-backups"
  oidc_provider_arn = "arn:aws:iam::123456789012:oidc-provider/oidc.eks.us-west-2.amazonaws.com/id/EXAMPLE"
  oidc_provider_url = "oidc.eks.us-west-2.amazonaws.com/id/EXAMPLE"
}

run "bucket_is_private_versioned_and_encrypted" {
  command = plan

  assert {
    condition = alltrue([
      aws_s3_bucket_public_access_block.this.block_public_acls,
      aws_s3_bucket_public_access_block.this.block_public_policy,
      aws_s3_bucket_public_access_block.this.ignore_public_acls,
      aws_s3_bucket_public_access_block.this.restrict_public_buckets,
    ])
    error_message = "All four public access blocks must be on."
  }

  assert {
    condition     = aws_s3_bucket_versioning.this.versioning_configuration[0].status == "Enabled"
    error_message = "Versioning must be enabled."
  }

  assert {
    condition     = aws_kms_key.backups.enable_key_rotation
    error_message = "The backup KMS key must rotate."
  }

  assert {
    condition     = !aws_s3_bucket.this.force_destroy
    error_message = "force_destroy must default to false."
  }
}

run "role_trusts_only_the_named_service_accounts" {
  command = plan

  assert {
    condition = strcontains(
      aws_iam_role.database.assume_role_policy,
      "system:serviceaccount:orders:orders-db"
    )
    error_message = "Trust policy must pin the namespace and service account."
  }

  assert {
    condition     = !strcontains(aws_iam_role.database.assume_role_policy, "system:serviceaccount:*")
    error_message = "Trust policy must not use a wildcard service account."
  }
}

run "role_cannot_touch_other_buckets" {
  command = plan

  assert {
    condition     = !strcontains(aws_iam_role_policy.database.policy, "\"*\"")
    error_message = "The policy must not use a wildcard resource."
  }
}
