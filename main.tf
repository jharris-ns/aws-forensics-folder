###############################################################################
# S3 Bucket — Netskope Forensics Storage
#
# Netskope requires an S3 bucket dedicated to forensic data.
# The docs specify no particular bucket settings — the security defaults
# below follow AWS best practice (Well-Architected Security Pillar).
###############################################################################

locals {
  forensic_bucket_name = var.forensic_bucket_name != "" ? var.forensic_bucket_name : "${var.role_name}-forensics"
}

resource "aws_s3_bucket" "forensics" {
  bucket        = local.forensic_bucket_name
  force_destroy = false

  tags = var.tags
}

resource "aws_s3_bucket_versioning" "forensics" {
  count  = var.enable_versioning ? 1 : 0
  bucket = aws_s3_bucket.forensics.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "forensics" {
  count  = var.enable_sse ? 1 : 0
  bucket = aws_s3_bucket.forensics.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_public_access_block" "forensics" {
  count  = var.block_public_access ? 1 : 0
  bucket = aws_s3_bucket.forensics.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

###############################################################################
# IAM Role & Policy — Cross-account access for Netskope
#
# Equivalent to the Netskope-provided CloudFormation template:
# https://ims-prod-ng.s3.eu-west-1.amazonaws.com/aws-template.yml
###############################################################################

resource "aws_iam_role" "cross_account_role" {
  name = var.role_name
  path = "/"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = ""
        Effect = "Allow"
        Principal = {
          AWS = [var.aws_principal]
        }
        Action = ["sts:AssumeRole"]
        Condition = {
          StringEquals = {
            "sts:ExternalId" = var.external_id
          }
        }
      }
    ]
  })

  tags = var.tags
}

resource "aws_iam_role_policy" "forensics_policy" {
  name = "ForensicsPolicy"
  role = aws_iam_role.cross_account_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:ListBucket",
          "s3:GetBucketLocation"
        ]
        Resource = [
          "${aws_s3_bucket.forensics.arn}/*",
          aws_s3_bucket.forensics.arn
        ]
      }
    ]
  })
}
