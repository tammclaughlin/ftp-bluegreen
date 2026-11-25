variable "region" {
  description = "AWS region everything is created in"
  type        = string
  default     = "eu-west-2"
}

variable "project" {
  description = "Prefix used to name every resource"
  type        = string
  default     = "ftplab"
}

variable "state_bucket" {
  description = "S3 bucket that holds Terraform state (must be globally unique)"
  type        = string
  default     = "tammclaughlin-ftplab-tfstate"
}

variable "sync_bucket" {
  description = "S3 bucket the sync job moves uploaded files into (must be globally unique)"
  type        = string
  default     = "tammclaughlin-ftplab-sync"
}

variable "create_github_oidc_provider" {
  description = "Set to false if this AWS account already trusts GitHub"
  type        = bool
  default     = false
}
