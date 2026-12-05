# ---------------------------------------------------------------------------
# infra/versions.tf: Terraform, the providers, and where to build
# ---------------------------------------------------------------------------
terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    archive = {
      source  = "hashicorp/archive" # makes the first zip of the app
      version = "~> 2.7"
    }
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project   = "nvit-cicd-lab"
      ManagedBy = "terraform"
    }
  }
}
