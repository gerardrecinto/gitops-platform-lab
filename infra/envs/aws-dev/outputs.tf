output "cluster_name" {
  value = module.eks.cluster_name
}

output "kubeconfig_command" {
  value = "aws eks update-kubeconfig --name ${module.eks.cluster_name} --region ${var.region}"
}

# Feed these to Flux: kubectl -n flux-system create configmap platform-vars --from-literal=...
output "flux_vars" {
  description = "Values the apps Kustomization substitutes (BACKUP_ROLE_ARN, BACKUP_BUCKET)."
  value = {
    BACKUP_ROLE_ARN = module.backup_store.role_arn
    BACKUP_BUCKET   = module.backup_store.bucket_name
  }
}

output "ecr_repository_url" {
  description = "docker push target for the edge image."
  value       = module.ecr.repository_url
}
