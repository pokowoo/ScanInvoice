output "source_bucket_id" { value = module.storage.src_bucket_id }
output "artifact_bucket_id" { value = module.storage.artifact_bucket_id }
output "table_name" { value = module.storage.table_name }
output "agent_image_arn" { value = module.agent.image_arn }
output "api_gateway_url" { value = module.apigateway.endpoint }