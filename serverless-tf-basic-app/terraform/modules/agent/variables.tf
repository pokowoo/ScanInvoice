variable "agent_source_dir" { type = string }
variable "src_bucket_id" { type = string }
variable "src_bucket_arn" { type = string }
variable "artifact_bucket_id" { type = string }
variable "artifact_bucket_arn" { type = string }
variable "table_name" { type = string }
variable "table_arn" { type = string }
variable "permissions_boundary_arn" { type = string }

variable "enabled_tools" {
  type        = list(string)
  description = "Tools the agent may use. Each one also controls an IAM statement."
  validation {
    condition     = alltrue([for t in var.enabled_tools : contains(["read_document", "validate_address_format", "save_address"], t)])
    error_message = "enabled_tools can only contain read_document, validate_address_format, and save_address."
  }
}