terraform {
  required_version = ">= 1.7.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  # Remote state – stored in S3, locked with DynamoDB
  # Run scripts/bootstrap-state.sh first, then fill in the names below
  backend "s3" {
    bucket         = "my-terraform-state-dev"       # replace after running bootstrap
    key            = "dev/terraform.tfstate"
    region         = "eu-west-1"
    encrypt        = true
    dynamodb_table = "terraform-state-lock-dev"     # replace after running bootstrap
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Environment = "dev"
      ManagedBy   = "terraform"
      Project     = var.project_name
    }
  }
}

module "vpc" {
  source = "../../modules/vpc"

  project_name         = var.project_name
  environment          = "dev"
  vpc_cidr             = var.vpc_cidr
  availability_zones   = var.availability_zones
  public_subnet_cidrs  = var.public_subnet_cidrs
  private_subnet_cidrs = var.private_subnet_cidrs
}

module "s3" {
  source = "../../modules/s3"

  project_name = var.project_name
  environment  = "dev"
}

module "iam" {
  source = "../../modules/iam"

  project_name = var.project_name
  environment  = "dev"
}
