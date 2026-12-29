terraform {
  backend "s3" {
    bucket       = "my-terraform-state-workshop-lab-3d7f10"
    key          = "application/terraform.tfstate"
    region       = "us-west-2"
    use_lockfile = true
  }

  required_providers {
    aws     = { source = "hashicorp/aws", version = "~> 5.0" }
    awscc   = { source = "hashicorp/awscc", version = ">= 1.106.0" }
    archive = { source = "hashicorp/archive", version = "~> 2.8" }
    random  = { source = "hashicorp/random", version = "~> 3.0" }
  }
}

provider "aws" {
  region = "us-west-2"
  default_tags {
    tags = {
      Project     = "invoice-agent"
      Environment = "workshop"
    }
  }
}

provider "awscc" {
  region = "us-west-2"
}
