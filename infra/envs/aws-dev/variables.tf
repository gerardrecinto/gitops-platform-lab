variable "region" {
  type    = string
  default = "us-west-2"
}

variable "name" {
  description = "Cluster and resource name prefix."
  type        = string
  default     = "gitops-lab"
}

variable "kubernetes_version" {
  type    = string
  default = "1.33"
}

variable "api_allowed_cidrs" {
  description = "CIDRs that may reach the public Kubernetes API. Leave empty for a private-only endpoint (needs a VPN or bastion)."
  type        = list(string)
  default     = []
}

variable "backup_bucket_name" {
  description = "Globally unique bucket name for database backups."
  type        = string
}

variable "lab_teardown" {
  description = "Let tofu destroy delete a non-empty backup bucket. Only for a throwaway lab."
  type        = bool
  default     = false
}

variable "edge_image" {
  description = "Full ECR image reference (pinned tag) for the ECS service. Leave null to create only the repository."
  type        = string
  default     = null
}
