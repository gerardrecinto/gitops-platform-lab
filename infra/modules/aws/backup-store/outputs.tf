output "bucket_name" {
  value = aws_s3_bucket.this.id
}

output "role_arn" {
  description = "Annotate the database service account with this (eks.amazonaws.com/role-arn)."
  value       = aws_iam_role.database.arn
}
