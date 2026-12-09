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

# Staging-Umgebung
module "tictactest" {
  source = "../../modules/tictactest"

  environment                = "staging"
  aws_region                 = var.aws_region
  instance_type              = var.instance_type
  key_name                   = var.key_name
  allow_ssh                  = true
  ssh_cidr                   = var.ssh_cidr
  instance_profile_name      = var.instance_profile_name
  bucket_env_suffix          = ""
  security_group_name_prefix = "tictactest-"
  termination_protection     = false
  enable_frontend_versioning = false
}
