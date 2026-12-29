resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}

module "storage" {
  source = "./modules/storage"
  suffix = random_string.suffix.result
}
data "aws_caller_identity" "current" {}

locals {
  # Set up by the workshop's IDE template. Every role this project creates must carry it.
  permissions_boundary_arn = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:policy/invoice-agent-permissions-boundary"
}

module "agent" {
  source                   = "./modules/agent"
  agent_source_dir         = "${path.root}/../agent"
  src_bucket_id            = module.storage.src_bucket_id
  src_bucket_arn           = module.storage.src_bucket_arn
  artifact_bucket_id       = module.storage.artifact_bucket_id
  artifact_bucket_arn      = module.storage.artifact_bucket_arn
  table_name               = module.storage.table_name
  table_arn                = module.storage.table_arn
  enabled_tools            = var.enabled_tools
  permissions_boundary_arn = local.permissions_boundary_arn
}
module "sqs" {
  source = "./modules/sqs"
}

module "control_plane" {
  source                   = "./modules/control-plane"
  microvm_image_arn        = module.agent.image_arn
  microvm_image_version    = module.agent.image_version
  execution_role_arn       = module.agent.execution_role_arn
  extraction_queue_arn     = module.sqs.extraction_queue_arn
  permissions_boundary_arn = local.permissions_boundary_arn
  model_id                 = var.model_id
  system_prompt            = templatefile("${path.root}/prompts/system.tftpl", { address_target = var.address_target })
  enabled_tools            = var.enabled_tools
  max_turns                = var.max_turns
}
module "apigateway" {
  source                   = "./modules/apigateway"
  extraction_queue_name    = module.sqs.extraction_queue_name
  extraction_queue_arn     = module.sqs.extraction_queue_arn
  permissions_boundary_arn = local.permissions_boundary_arn
}