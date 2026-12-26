locals {
  dollars_a_month = 20
}

provider "aws" {
  region = "us-east-1"
}

data "aws_ssm_parameter" "email" {
  name = "/infra/email"
}
