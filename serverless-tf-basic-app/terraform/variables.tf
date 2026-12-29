variable "model_id" {
  type    = string
  default = "us.anthropic.claude-haiku-4-5-20251001-v1:0"
}

variable "address_target" {
  type    = string
  default = "client"
  validation {
    condition     = contains(["client", "seller"], var.address_target)
    error_message = "address_target must be client or seller."
  }
}

variable "enabled_tools" {
  type    = list(string)
  default = ["read_document", "validate_address_format", "save_address"]
}

variable "max_turns" {
  type    = number
  default = 8
}