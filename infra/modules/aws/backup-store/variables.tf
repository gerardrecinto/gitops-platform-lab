variable "bucket_name" {
  description = "Globally unique S3 bucket name for database backups and WAL archive."
  type        = string
}

variable "oidc_provider_arn" {
  description = "ARN of the cluster OIDC provider (from the eks module)."
  type        = string
}

variable "oidc_provider_url" {
  description = "Cluster OIDC issuer without https:// (from the eks module)."
  type        = string
}

variable "namespace" {
  description = "Kubernetes namespace of the database."
  type        = string
  default     = "orders"
}

variable "service_accounts" {
  description = "Service accounts allowed to use the bucket. CloudNativePG names one after each Cluster; the second is the restore target."
  type        = list(string)
  default     = ["orders-db", "orders-db-restored"]
}

variable "noncurrent_version_days" {
  description = "Days to keep overwritten or deleted object versions."
  type        = number
  default     = 30
}

variable "force_destroy" {
  description = "Allow destroying a non-empty bucket. Keep false outside throwaway labs."
  type        = bool
  default     = false
}

variable "tags" {
  type    = map(string)
  default = {}
}
