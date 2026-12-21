#***************************************************************************
# Versions, the provider and where the state lives
#***************************************************************************

terraform {
  # OpenTofu, the 1.13 line. The folder is named terraform/ because the
  # language is; the tool that runs it is tofu.
  required_version = "~> 1.13.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "6.75.0"
    }
  }

  # The bucket, key and region come from backend.hcl, which is not in git:
  #   tofu init -backend-config=backend.hcl
  # bootstrap/ creates that bucket.
  backend "s3" {}
}

# One region. CloudFront only takes certificates from us-east-1, and a site
# this size has no reason to live in two places.
provider "aws" {
  region = "us-east-1"

  default_tags {
    tags = {
      Project   = var.project
      ManagedBy = "opentofu"
    }
  }
}
