terraform {
  required_version = "~> 1.13"

  backend "s3" {
    bucket       = var.bucket
    key          = "tofu/clearml-aws-autoscaler.tfstate"
    region       = "us-east-1"
    use_lockfile = true
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
  }
}

variable "bucket" {
  type        = string
  description = "Holds OpenTofu's notes. The scripts in shared set it."
}
