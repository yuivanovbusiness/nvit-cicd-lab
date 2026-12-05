# ---------------------------------------------------------------------------
# infra/variables.tf: the inputs. Your values go in terraform.tfvars.
# ---------------------------------------------------------------------------
variable "region" {
  description = "AWS region for the Lambda function"
  type        = string
  default     = "us-east-2"
}

variable "function_name" {
  description = "Name of the Lambda function"
  type        = string
  default     = "nvit-cicd-api"
}

variable "github_owner" {
  description = "Your GitHub username (the owner of the repository)"
  type        = string
}

variable "github_repo" {
  description = "The repository name"
  type        = string
  default     = "nvit-cicd-lab"
}

variable "create_oidc_provider" {
  description = "false if your AWS account already trusts GitHub"
  type        = bool
  default     = true
}
