terraform {
  required_providers {
    aws     = { source = "hashicorp/aws", version = "~> 5.0" }
    awscc   = { source = "hashicorp/awscc", version = ">= 1.106.0" }
    archive = { source = "hashicorp/archive", version = "~> 2.8" }
  }
}