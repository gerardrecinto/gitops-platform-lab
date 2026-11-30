variable "name" {
  description = "Cluster, service and task family name."
  type        = string
}

variable "vpc_id" {
  type = string
}

variable "private_subnet_ids" {
  type = list(string)
}

variable "image" {
  description = "Full image reference, pinned by tag or digest. Never ':latest'."
  type        = string

  validation {
    condition     = !endswith(var.image, ":latest") && (strcontains(var.image, ":") || strcontains(var.image, "@sha256:"))
    error_message = "Pin the image by tag or digest; ':latest' and untagged images are rejected."
  }
}

variable "container_port" {
  type    = number
  default = 8080
}

variable "cpu" {
  description = "Fargate task CPU units."
  type        = number
  default     = 256
}

variable "memory" {
  description = "Fargate task memory in MiB."
  type        = number
  default     = 512
}

variable "desired_count" {
  type    = number
  default = 2
}

variable "max_count" {
  description = "Upper bound for target-tracking autoscaling."
  type        = number
  default     = 6
}

variable "target_group_arn" {
  description = "Optional ALB target group to register tasks with."
  type        = string
  default     = null
}

variable "ingress_cidrs" {
  description = "CIDRs allowed to reach the container port. Usually the VPC range or the ALB subnets."
  type        = list(string)
}

variable "log_retention_days" {
  type    = number
  default = 30
}

variable "tags" {
  type    = map(string)
  default = {}
}
