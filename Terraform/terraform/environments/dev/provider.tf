# ============================================================
# PROVIDER + BACKEND CONFIGURATION
# ============================================================

terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  # INTERVIEW TIP: In production (like Jeep.com), the state file is stored
  # in S3 with a DynamoDB table for state locking — so multiple engineers
  # can't run terraform apply at the same time and corrupt the state.
  # For your local dev, we comment this out and use local state.
  #
  # backend "s3" {
  #   bucket         = "jeep-portfolio-tfstate"
  #   key            = "dev/terraform.tfstate"
  #   region         = "us-east-1"
  #   dynamodb_table = "jeep-portfolio-tflock"
  #   encrypt        = true
  # }
}

provider "aws" {
  region = var.aws_region

  # Tags applied to EVERY resource Terraform creates.
  # In a real Jeep.com environment, these tags drive cost allocation reports —
  # finance can see exactly what the configurator service costs per month.
  default_tags {
    tags = {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "Terraform"
      Owner       = "DevOps-Team"
    }
  }
}
