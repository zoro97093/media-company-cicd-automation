
terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region  = "ap-south-1"
  profile = "terraform-deployer"

  default_tags {
    tags = {
      Project     = "MediaCompany-CICD"
      ManagedBy   = "Terraform"
      Environment = "Shared"
    }
  }
}
