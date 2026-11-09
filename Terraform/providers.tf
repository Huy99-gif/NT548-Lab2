terraform {
  required_version = ">= 1.10.0" # use_lockfile (khóa state native của S3) cần Terraform >= 1.10

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  # Remote state trên S3 để GitHub Actions (runner tạm thời) dùng chung state.
  # Tên bucket KHÔNG hardcode ở đây, truyền khi init: -backend-config="bucket=<tên-bucket>"
  backend "s3" {
    key          = "lab02/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project   = var.project_name
      Course    = "NT548"
      ManagedBy = "terraform"
    }
  }
}
