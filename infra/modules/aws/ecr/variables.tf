variable "name" {
  description = "Repository name."
  type        = string
}

variable "keep_last_images" {
  description = "Tagged images to keep. Older ones expire."
  type        = number
  default     = 30
}

variable "force_delete" {
  description = "Delete the repository even if it holds images. Lab teardown only."
  type        = bool
  default     = false
}

variable "pull_principal_arns" {
  description = "IAM role ARNs allowed to pull, for example the ECS task execution role."
  type        = list(string)
  default     = []
}

variable "tags" {
  type    = map(string)
  default = {}
}
