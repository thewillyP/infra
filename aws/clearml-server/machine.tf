data "aws_ssm_parameter" "amazon_linux" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-arm64"
}

data "aws_ec2_instance_type_offerings" "zones" {
  location_type = "availability-zone"

  filter {
    name   = "instance-type"
    values = [local.machine_type]
  }
}

resource "aws_vpc" "net" {
  cidr_block = "10.0.0.0/16"
  tags       = { Name = "clearml-server" }
}

resource "aws_internet_gateway" "net" {
  vpc_id = aws_vpc.net.id
  tags   = { Name = "clearml-server" }
}

resource "aws_subnet" "net" {
  vpc_id            = aws_vpc.net.id
  cidr_block        = "10.0.0.0/24"
  availability_zone = sort(data.aws_ec2_instance_type_offerings.zones.locations)[0]
  tags              = { Name = "clearml-server" }

  lifecycle {
    ignore_changes = [availability_zone]
  }
}

resource "aws_route_table" "net" {
  vpc_id = aws_vpc.net.id
  tags   = { Name = "clearml-server" }

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.net.id
  }
}

resource "aws_route_table_association" "net" {
  subnet_id      = aws_subnet.net.id
  route_table_id = aws_route_table.net.id
}

resource "aws_security_group" "only_out" {
  name        = "clearml-server"
  description = "Nothing can connect to the machine"
  vpc_id      = aws_vpc.net.id

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_iam_role" "machine" {
  name = "clearml-server"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "ec2.amazonaws.com" }
    }]
  })
}

resource "aws_iam_instance_profile" "machine" {
  name = "clearml-server"
  role = aws_iam_role.machine.name
}

resource "aws_iam_role_policy_attachment" "takes_commands" {
  role       = aws_iam_role.machine.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy" "machine" {
  name = "clearml-server"
  role = aws_iam_role.machine.name
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "ssm:GetParametersByPath"
        Resource = ["${local.parameters}/clearml/server*", "${local.parameters}/clearml/jobs*"]
      },
      {
        Effect      = "Deny"
        Action      = "ssm:GetParameter*"
        NotResource = ["${local.parameters}/clearml/server*", "${local.parameters}/clearml/jobs*"]
      },
      {
        Effect   = "Allow"
        Action   = "s3:ListBucket"
        Resource = ["arn:aws:s3:::${var.bucket}", aws_s3_bucket.files.arn]
      },
      {
        Effect   = "Allow"
        Action   = ["s3:GetObject", "s3:PutObject", "s3:AbortMultipartUpload"]
        Resource = "arn:aws:s3:::${var.bucket}/clearml-server/*"
      },
      {
        Effect   = "Allow"
        Action   = ["s3:GetObject", "s3:DeleteObject"]
        Resource = "${aws_s3_bucket.files.arn}/*"
      },
    ]
  })
}

resource "aws_instance" "machine" {
  count = var.on ? 1 : 0

  ami                         = data.aws_ssm_parameter.amazon_linux.insecure_value
  instance_type               = local.machine_type
  subnet_id                   = aws_subnet.net.id
  vpc_security_group_ids      = [aws_security_group.only_out.id]
  associate_public_ip_address = true
  iam_instance_profile        = aws_iam_instance_profile.machine.name
  tags                        = { Name = "clearml-server" }

  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  root_block_device {
    volume_type = "gp3"
    volume_size = local.disk_gb
    encrypted   = true
  }

  # A machine that is on holds data that is not in S3 yet, so no change here may replace it.
  lifecycle {
    ignore_changes = all
  }

  depends_on = [
    aws_iam_role_policy.machine,
    aws_iam_role_policy_attachment.takes_commands,
    aws_route_table_association.net,
    aws_ssm_parameter.server,
    aws_ssm_parameter.jobs,
  ]
}

output "machine" {
  value = join("", aws_instance.machine[*].id)
}
