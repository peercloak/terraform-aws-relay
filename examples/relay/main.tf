# A PeerCloak relay of mode relay. See ../../README.md for the order of the steps.

terraform {
  required_version = ">= 1.5"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = var.tags
  }
}

module "relay" {
  source = "../.."

  name                   = var.name
  mode                   = "relay"
  controller_url         = var.controller_url
  enrollment_token       = var.enrollment_token
  vpc_id                 = var.vpc_id
  subnet_id              = var.subnet_id
  architecture           = var.architecture
  ami_id                 = var.ami_id
  image_owner_account_id = var.image_owner_account_id
  tags                   = var.tags
}
