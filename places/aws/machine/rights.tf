resource "aws_iam_role" "machine" {
  name = var.what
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
  name = var.what
  role = aws_iam_role.machine.name
}

resource "aws_iam_role_policy_attachment" "takes_commands" {
  role       = aws_iam_role.machine.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy" "copy" {
  name = "copy-of-the-data"
  role = aws_iam_role.machine.name
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "s3:ListBucket"
        Resource = "arn:aws:s3:::${var.bucket}"
      },
      {
        Effect   = "Allow"
        Action   = ["s3:GetObject", "s3:PutObject", "s3:AbortMultipartUpload"]
        Resource = "arn:aws:s3:::${var.bucket}/${var.what}/*"
      },
    ]
  })
}

# What the thing itself may do. The folder of the thing makes a policy with the name of the thing.
data "aws_iam_policy" "thing" {
  count = var.own_rights ? 1 : 0
  name  = var.what
}

resource "aws_iam_role_policy_attachment" "thing" {
  count      = var.own_rights ? 1 : 0
  role       = aws_iam_role.machine.name
  policy_arn = data.aws_iam_policy.thing[0].arn
}

# The policy of AWS above lets a machine read the whole Parameter Store, so a thing without rights of its own gets this.
resource "aws_iam_role_policy" "no_secrets" {
  count = var.own_rights ? 0 : 1
  name  = "no-secrets"
  role  = aws_iam_role.machine.name
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Deny"
      Action   = "ssm:GetParameter*"
      Resource = "*"
    }]
  })
}
