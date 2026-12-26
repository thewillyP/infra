resource "aws_s3_bucket_versioning" "copies" {
  bucket = var.bucket

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "copies" {
  bucket     = var.bucket
  depends_on = [aws_s3_bucket_versioning.copies]

  rule {
    id     = "throw away a replaced copy after a day"
    status = "Enabled"
    filter {}

    noncurrent_version_expiration {
      noncurrent_days = 1
    }
    abort_incomplete_multipart_upload {
      days_after_initiation = 1
    }
  }
}
