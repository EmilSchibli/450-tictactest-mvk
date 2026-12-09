terraform {
  required_version = ">= 1.6.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.70"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

# Prod-Umgebung
module "tictactest" {
  source = "../../modules/tictactest"

  environment                = "prod"
  aws_region                 = var.aws_region
  instance_type              = var.instance_type
  key_name                   = var.key_name
  allow_ssh                  = false
  instance_profile_name      = var.instance_profile_name
  bucket_env_suffix          = "-prod"
  termination_protection     = true
  enable_frontend_versioning = true
}
