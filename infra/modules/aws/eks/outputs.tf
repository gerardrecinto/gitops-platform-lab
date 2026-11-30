output "cluster_name" {
  value = aws_eks_cluster.this.name
}

output "cluster_endpoint" {
  value = aws_eks_cluster.this.endpoint
}

output "oidc_provider_arn" {
  description = "Pass to backup-store (or any IRSA role) as the trust anchor."
  value       = aws_iam_openid_connect_provider.this.arn
}

output "oidc_provider_url" {
  description = "Issuer URL without the scheme."
  value       = replace(aws_iam_openid_connect_provider.this.url, "https://", "")
}
