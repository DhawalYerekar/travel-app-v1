terraform {
  required_version = ">= 1.10" # S3 native state locking (use_lockfile) needs 1.10+
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 5.0" }
  }

  backend "s3" {
    # Fill these in (or pass with -backend-config). Bucket comes from 00-state-backend.
    bucket       = "REPLACE_WITH_STATE_BUCKET"
    key          = "demo/01-jenkins/terraform.tfstate"
    region       = "ap-south-1"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = var.region
  default_tags {
    tags = { Project = var.project, ManagedBy = "terraform", Stack = "jenkins" }
  }
}
