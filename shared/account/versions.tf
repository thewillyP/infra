terraform {
  required_version = "~> 1.13"

  backend "s3" {
    bucket       = var.bucket
    key          = "tofu/aws-shared.tfstate"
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
  description = "Holds OpenTofu's notes and a copy of the data of each thing. The scripts in shared set it."
}
