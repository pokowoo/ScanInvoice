data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

locals {
  # One IAM statement per tool. A tool that is not enabled gets no permission.
  tool_statements = {
    read_document = {
      Sid    = "ReadDocumentTool", Effect = "Allow",
      Action = ["s3:GetObject"], Resource = ["${var.src_bucket_arn}/*"]
    }
    save_address = {
      Sid    = "SaveAddressTool", Effect = "Allow",
      Action = ["dynamodb:PutItem"], Resource = [var.table_arn]
    }
  }

  # The two models this workshop uses, called through the US cross-Region inference
  # profile. The profile routes each request to one of three Regions.
  models        = ["anthropic.claude-sonnet-5-5", "anthropic.claude-haiku-4-5-20251001-v1:0"]
  model_regions = ["us-east-1", "us-east-2", "us-west-2"]

  model_statement = {
    Sid = "InvokeModel", Effect = "Allow", Action = ["bedrock:InvokeModel"],
    Resource = concat(
      [for m in local.models : "arn:aws:bedrock:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:inference-profile/us.${m}"],
      [for p in setproduct(local.models, local.model_regions) : "arn:aws:bedrock:${p[1]}::foundation-model/${p[0]}"]
    )
  }

  enabled_statements = [for t in var.enabled_tools : local.tool_statements[t] if contains(keys(local.tool_statements), t)]
}

resource "aws_iam_role" "execution_role" {
  name                 = "agent_execution_role"
  permissions_boundary = var.permissions_boundary_arn
  assume_role_policy = jsonencode({
    Version   = "2012-10-17",
    Statement = [{ Effect = "Allow", Principal = { Service = "lambda.amazonaws.com" }, Action = ["sts:AssumeRole", "sts:TagSession"] }]
  })
}

resource "aws_iam_role_policy" "execution_policy" {
  name = "agent_execution_policy"
  role = aws_iam_role.execution_role.id
  policy = jsonencode({
    Version   = "2012-10-17",
    Statement = concat([local.model_statement], local.enabled_statements)
  })
}

data "archive_file" "agent_zip" {
  type        = "zip"
  source_dir  = var.agent_source_dir
  output_path = "${path.module}/agent.zip"
  excludes    = ["node_modules", "test", "local.mjs"]
}

resource "aws_s3_object" "agent_artifact" {
  bucket = var.artifact_bucket_id
  key    = "artifacts/agent.zip"
  source = data.archive_file.agent_zip.output_path
  etag   = data.archive_file.agent_zip.output_md5
}

# Lambda uses this role while it builds the image.
resource "aws_iam_role" "build_role" {
  name                 = "agent_build_role"
  permissions_boundary = var.permissions_boundary_arn
  assume_role_policy = jsonencode({
    Version   = "2012-10-17",
    Statement = [{ Effect = "Allow", Principal = { Service = "lambda.amazonaws.com" }, Action = ["sts:AssumeRole", "sts:TagSession"] }]
  })
}

resource "aws_iam_role_policy" "build_policy" {
  name = "agent_build_policy"
  role = aws_iam_role.build_role.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      { Effect = "Allow", Action = ["s3:GetObject"], Resource = ["${var.artifact_bucket_arn}/*"] },
      { Effect = "Allow", Action = ["logs:CreateLogGroup", "logs:CreateLogStream", "logs:PutLogEvents"], Resource = ["arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:/aws/lambda-microvms/invoice-agent:*"] }
    ]
  })
}

resource "awscc_lambda_microvm_image" "agent" {
  name               = "invoice-agent"
  description        = "AcmeCorp invoice agent"
  base_image_arn     = "arn:aws:lambda:${data.aws_region.current.name}:aws:microvm-image:al2023-1"
  base_image_version = "1"
  build_role_arn     = aws_iam_role.build_role.arn
  code_artifact      = { uri = "s3://${var.artifact_bucket_id}/${aws_s3_object.agent_artifact.key}" }
  cpu_configurations = [{ architecture = "ARM_64" }]
  resources          = [{ minimum_memory_in_mi_b = 2048 }]

  # The agent reaches Amazon Bedrock, S3, and DynamoDB over the internet.
  egress_network_connectors = ["arn:aws:lambda:${data.aws_region.current.name}:aws:network-connector:aws-network-connector:INTERNET_EGRESS"]

  # Only where the tools read and write. The model, prompt, and tools arrive with each job.
  environment_variables = [
    { key = "SRC_BUCKET", value = var.src_bucket_id },
    { key = "TABLE_NAME", value = var.table_name }
  ]

  additional_os_capabilities = ["ALL"]
  hooks                      = { microvm_hooks = { run = "DISABLED" } }
  logging                    = { cloudwatch = { log_group = "/aws/lambda-microvms/invoice-agent" } }
}