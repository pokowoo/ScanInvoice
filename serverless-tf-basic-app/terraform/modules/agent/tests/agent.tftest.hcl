mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = { account_id = "123456789012" }
  }
  mock_data "aws_region" {
    defaults = { name = "us-west-2" }
  }
}
mock_provider "awscc" {}

variables {
  agent_source_dir         = "../../../agent"
  src_bucket_id            = "src-bucket-test"
  src_bucket_arn           = "arn:aws:s3:::src-bucket-test"
  artifact_bucket_id       = "artifact-bucket-test"
  artifact_bucket_arn      = "arn:aws:s3:::artifact-bucket-test"
  table_name               = "address-records-test"
  table_arn                = "arn:aws:dynamodb:us-west-2:123456789012:table/address-records-test"
  enabled_tools            = ["read_document", "validate_address_format", "save_address"]
  permissions_boundary_arn = "arn:aws:iam::123456789012:policy/invoice-agent-permissions-boundary"
}

run "agent_can_only_write_one_table" {
  command = plan
  assert {
    condition = alltrue([
      for s in jsondecode(aws_iam_role_policy.execution_policy.policy).Statement :
      alltrue([for a in s.Action : !startswith(a, "dynamodb:") || a == "dynamodb:PutItem"])
    ])
    error_message = "The agent may only call dynamodb:PutItem."
  }
}

run "removing_a_tool_removes_its_permission" {
  command = plan
  variables {
    enabled_tools = ["read_document", "validate_address_format"]
  }
  assert {
    condition     = !contains([for s in jsondecode(aws_iam_role_policy.execution_policy.policy).Statement : s.Sid], "SaveAddressTool")
    error_message = "Disabling save_address must also remove its DynamoDB permission."
  }
}

run "rejects_unknown_tools" {
  command = plan
  variables {
    enabled_tools = ["read_document", "delete_table"]
  }
  expect_failures = [var.enabled_tools]
}