variable "microvm_image_arn" { type = string }
variable "microvm_image_version" { type = string }
variable "execution_role_arn" { type = string }
variable "extraction_queue_arn" { type = string }
variable "permissions_boundary_arn" { type = string }

variable "model_id" { type = string }
variable "system_prompt" { type = string }
variable "enabled_tools" { type = list(string) }
variable "max_turns" { type = number }