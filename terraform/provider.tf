terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  backend "s3" {
    bucket  = "terraform-state-muneeb-2025"   # 👈 replace with your actual bucket name
    key     = "terraform.tfstate"             # file name for the state inside the bucket
    region  = "eu-north-1"                    # your AWS region
    encrypt = true                            # enable server-side encryption
  }
}

provider "aws" {
  region = "eu-north-1"
}
