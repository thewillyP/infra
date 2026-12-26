data "aws_ec2_instance_type" "machine" {
  instance_type = var.machine_type
}

locals {
  chip = contains(data.aws_ec2_instance_type.machine.supported_architectures, "arm64") ? "arm64" : "x86_64"
  gpu  = length(data.aws_ec2_instance_type.machine.gpus) > 0

  # Both are Amazon Linux 2023. The one for GPUs is made for the AWS service ECS and has the NVIDIA driver.
  image = local.gpu ? "ecs/optimized-ami/amazon-linux-2023/gpu/recommended/image_id" : (
    "ami-amazon-linux-latest/al2023-ami-kernel-default-${local.chip}"
  )
}

data "aws_ssm_parameter" "amazon_linux" {
  name = "/aws/service/${local.image}"
}

data "aws_ec2_instance_type_offerings" "zones" {
  location_type = "availability-zone"

  filter {
    name   = "instance-type"
    values = [var.machine_type]
  }
}

data "aws_vpc" "net" {
  default = true
}

data "aws_subnets" "net" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.net.id]
  }
  filter {
    name   = "default-for-az"
    values = ["true"]
  }
  filter {
    name   = "availability-zone"
    values = data.aws_ec2_instance_type_offerings.zones.locations
  }
}

resource "aws_security_group" "only_out" {
  name        = var.what
  description = "Nothing can connect to the machine"
  vpc_id      = data.aws_vpc.net.id

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_instance" "machine" {
  count = var.on ? 1 : 0

  ami                         = data.aws_ssm_parameter.amazon_linux.insecure_value
  instance_type               = var.machine_type
  subnet_id                   = sort(data.aws_subnets.net.ids)[0]
  vpc_security_group_ids      = [aws_security_group.only_out.id]
  associate_public_ip_address = true
  iam_instance_profile        = aws_iam_instance_profile.machine.name
  tags                        = { Name = var.what }

  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  root_block_device {
    volume_type           = "gp3"
    volume_size           = var.disk_gb
    encrypted             = true
    delete_on_termination = true
    tags                  = { Name = var.what }
  }

  # A machine that is on holds data that is not in S3 yet, so no change here may replace it.
  lifecycle {
    ignore_changes = all

    postcondition {
      condition     = self.instance_type == var.machine_type
      error_message = "${var.what} is already on, on the machine ${self.instance_type}. Stop it first."
    }
  }

  depends_on = [
    aws_iam_role_policy.copy,
    aws_iam_role_policy_attachment.takes_commands,
    aws_iam_role_policy_attachment.thing,
    aws_iam_role_policy.no_secrets,
  ]
}

output "machine" {
  value = join("", aws_instance.machine[*].id)
}
