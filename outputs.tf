output "cross_account_role_arn" {
  description = "The cross-account role ARN that Netskope will use"
  value       = aws_iam_role.cross_account_role.arn
}

output "bucket_name" {
  description = "Name of the Netskope forensics S3 bucket"
  value       = aws_s3_bucket.forensics.id
}

output "bucket_arn" {
  description = "ARN of the Netskope forensics S3 bucket"
  value       = aws_s3_bucket.forensics.arn
}
