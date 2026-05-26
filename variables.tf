variable "aws_region" {
  description = "AWS region to deploy the IAM resources"
  type        = string
}

variable "forensic_bucket_name" {
  description = "Name of the S3 bucket to create for forensic data storage. If empty, defaults to <role_name>-forensics"
  type        = string
  default     = ""
}

variable "enable_versioning" {
  description = "Enable S3 bucket versioning (AWS best practice — protects against accidental overwrites/deletes)"
  type        = bool
  default     = true
}

variable "enable_sse" {
  description = "Enable S3 server-side encryption with AES256 (AWS best practice — encrypts data at rest)"
  type        = bool
  default     = true
}

variable "block_public_access" {
  description = "Block all public access to the S3 bucket (AWS best practice)"
  type        = bool
  default     = true
}

variable "role_name" {
  description = "Name of the IAM role to create (from URL: param_roleName)"
  type        = string
}

variable "aws_principal" {
  description = "Netskope AWS principal ARN (from URL: param_awsPrincipal)"
  type        = string
  default     = "arn:aws:iam::440744221188:role/netskope-forensic-role"
}

variable "external_id" {
  description = "External ID from Netskope tenant setup (from URL: param_externalID)"
  type        = string
  sensitive   = true
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default = {
    Project   = "netskope-forensics"
    ManagedBy = "terraform"
  }
}
