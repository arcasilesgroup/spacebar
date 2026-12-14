# A small Terraform configuration, enough of HCL to colour.
terraform {
  required_version = ">= 1.9"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.60"
    }
  }
}

variable "bucket_names" {
  type        = list(string)
  default     = ["logs", "assets"]
  description = "Buckets the site writes to"
}

locals {
  is_production = var.environment == "production"
  bucket_count  = length(var.bucket_names)
  tags = {
    team = "arcasiles"
    cost = local.is_production ? "prod" : "dev"
  }
}

resource "aws_s3_bucket" "site" {
  for_each = toset(var.bucket_names)
  bucket   = "arcasiles-${each.key}-${local.bucket_count}"

  versioning {
    enabled = local.is_production
  }
}

output "buckets" {
  value = [for name in var.bucket_names : "${name}.arcasiles.com"]
}

# A heredoc keeps its own lines.
resource "aws_iam_policy" "read" {
  policy = <<-POLICY
    {
      "Version": "2012-10-17",
      "Statement": [{ "Effect": "Allow", "Action": "s3:GetObject" }]
    }
  POLICY
}
