resource "aws_s3_bucket" "files" {
  bucket = local.files_bucket

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "files" {
  bucket = aws_s3_bucket.files.id

  rule {
    id     = "throw away uploads that never finished"
    status = "Enabled"
    filter {}

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

resource "aws_iam_user" "jobs" {
  name = "clearml-jobs"
}

resource "aws_iam_access_key" "jobs" {
  user = aws_iam_user.jobs.name
}

resource "aws_iam_user_policy" "jobs" {
  name = "clearml-files"
  user = aws_iam_user.jobs.name
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["s3:ListBucket", "s3:GetBucketLocation"]
        Resource = aws_s3_bucket.files.arn
      },
      {
        Effect   = "Allow"
        Action   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject", "s3:AbortMultipartUpload", "s3:RestoreObject"]
        Resource = "${aws_s3_bucket.files.arn}/*"
      },
    ]
  })
}

# What the machine of the server may do on AWS besides saving its data: read the settings of the server. It uses this
# policy by its name.
resource "aws_iam_policy" "server" {
  name = "clearml-server"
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
    ]
  })
}
