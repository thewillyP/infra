variable "on" {
  type        = bool
  description = "Whether the machine exists. Everything else always does, and of that only what is in S3 costs money."
}

locals {
  machine_type    = "r7g.xlarge"
  disk_gb         = 50
  dollars_a_month = 20

  domain       = "thewillyp.com"
  web_name     = "clearml.${local.domain}"
  api_name     = "clearml-api.${local.domain}"
  files_bucket = "thewillyp-clearml"
}

provider "aws" {
  region = "us-east-1"
}

provider "cloudflare" {
  api_token = ephemeral.aws_ssm_parameter.cloudflare_token.value
}

data "aws_region" "here" {}

data "aws_caller_identity" "me" {}

locals {
  parameters = "arn:aws:ssm:${data.aws_region.here.region}:${data.aws_caller_identity.me.account_id}:parameter"
}

ephemeral "aws_ssm_parameter" "cloudflare_token" {
  arn = "${local.parameters}/infra/cloudflare-token"
}

data "aws_ssm_parameter" "email" {
  name = "/infra/email"
}
