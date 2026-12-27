data "aws_caller_identity" "me" {}

locals {
  account    = data.aws_caller_identity.me.account_id
  ec2        = "arn:aws:ec2:${data.aws_region.here.region}"
  parameters = "arn:aws:ssm:${data.aws_region.here.region}:${local.account}:parameter"
}

resource "aws_iam_user" "autoscaler" {
  name = "clearml-aws-autoscaler"
}

resource "aws_iam_access_key" "autoscaler" {
  user = aws_iam_user.autoscaler.name
}

# It can only start the machines in queues.yaml, and only delete machines that it started.
resource "aws_iam_user_policy" "autoscaler" {
  name = "machines-for-jobs"
  user = aws_iam_user.autoscaler.name
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "ec2:RunInstances"
        Resource = "${local.ec2}:${local.account}:instance/*"
        Condition = {
          StringEquals = {
            "aws:RequestTag/Name" = local.name
            "ec2:InstanceType"    = distinct([for wanted in values(local.queues) : wanted.machine_type])
          }
        }
      },
      {
        Effect    = "Allow"
        Action    = "ec2:RunInstances"
        Resource  = "${local.ec2}:${local.account}:volume/*"
        Condition = { StringEquals = { "aws:RequestTag/Name" = local.name } }
      },
      {
        Effect = "Allow"
        Action = "ec2:RunInstances"
        Resource = concat(
          ["${local.ec2}:${local.account}:network-interface/*", aws_security_group.only_out.arn],
          distinct([for id in values(local.subnets) : "${local.ec2}:${local.account}:subnet/${id}"]),
          distinct([for machine in values(local.machines) : "${local.ec2}::image/${machine.ami_id}"]),
        )
      },
      {
        Effect    = "Allow"
        Action    = "ec2:CreateTags"
        Resource  = ["${local.ec2}:${local.account}:instance/*", "${local.ec2}:${local.account}:volume/*"]
        Condition = { StringEquals = { "ec2:CreateAction" = "RunInstances" } }
      },
      {
        Effect    = "Allow"
        Action    = ["ec2:TerminateInstances", "ec2:GetConsoleOutput"]
        Resource  = "${local.ec2}:${local.account}:instance/*"
        Condition = { StringEquals = { "aws:ResourceTag/Name" = local.name } }
      },
      {
        Effect   = "Allow"
        Action   = ["ec2:DescribeInstances", "ec2:DescribeVolumes"]
        Resource = "*"
      },
      # AWS makes this role in the account when the first spot machine starts.
      {
        Effect    = "Allow"
        Action    = "iam:CreateServiceLinkedRole"
        Resource  = "arn:aws:iam::${local.account}:role/aws-service-role/spot.amazonaws.com/*"
        Condition = { StringEquals = { "iam:AWSServiceName" = "spot.amazonaws.com" } }
      },
    ]
  })
}

locals {
  autoscaler = {
    AWS_ACCESS_KEY_ID     = aws_iam_access_key.autoscaler.id
    AWS_SECRET_ACCESS_KEY = aws_iam_access_key.autoscaler.secret
    AWS_DEFAULT_REGION    = data.aws_region.here.region
    MACHINE_NAME          = local.name
    IDLE_MINUTES          = local.settings.idle_minutes
    AT_MOST               = jsonencode({ for queue, wanted in local.queues : queue => wanted.at_most })
    MACHINES              = jsonencode(local.machines)
  }
}

resource "aws_ssm_parameter" "autoscaler" {
  for_each = nonsensitive(toset(keys(local.autoscaler)))

  name  = "/clearml/aws-autoscaler/${each.value}"
  type  = "SecureString"
  tier  = "Intelligent-Tiering"
  value = local.autoscaler[each.value]
}

# What the machine of the autoscaler may do if it runs on AWS: read these settings and those of the jobs. It uses this
# policy by its name.
resource "aws_iam_policy" "autoscaler" {
  name = "clearml-aws-autoscaler"
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "ssm:GetParametersByPath"
        Resource = ["${local.parameters}/clearml/aws-autoscaler*", "${local.parameters}/clearml/jobs*"]
      },
      {
        Effect      = "Deny"
        Action      = "ssm:GetParameter*"
        NotResource = ["${local.parameters}/clearml/aws-autoscaler*", "${local.parameters}/clearml/jobs*"]
      },
    ]
  })
}
