resource "aws_iam_role" "control_plane_role" {
  name                 = "control_plane_role"
  permissions_boundary = var.permissions_boundary_arn
  assume_role_policy = jsonencode({
    Version   = "2012-10-17",
    Statement = [{ Effect = "Allow", Principal = { Service = "lambda.amazonaws.com" }, Action = "sts:AssumeRole" }]
  })
}

resource "aws_iam_role_policy" "control_plane_policy" {
  name = "control_plane_policy"
  role = aws_iam_role.control_plane_role.id
  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Effect   = "Allow",
        Action   = ["lambda:RunMicrovm", "lambda:GetMicrovm", "lambda:CreateMicrovmAuthToken", "lambda:TerminateMicrovm"],
        Resource = [var.microvm_image_arn]
      },
      {
        Effect = "Allow",
        Action = ["lambda:PassNetworkConnector"],
        Resource = [
          "arn:aws:lambda:*:aws:network-connector:aws-network-connector:ALL_INGRESS",
          "arn:aws:lambda:*:aws:network-connector:aws-network-connector:INTERNET_EGRESS"
        ]
      },
      { Effect = "Allow", Action = ["iam:PassRole"], Resource = [var.execution_role_arn] },
      {
        Effect   = "Allow",
        Action   = ["sqs:ReceiveMessage", "sqs:DeleteMessage", "sqs:GetQueueAttributes"],
        Resource = [var.extraction_queue_arn]
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "control_plane_logs" {
  role       = aws_iam_role.control_plane_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

data "archive_file" "control_plane_zip" {
  type        = "zip"
  source_dir  = "${path.root}/../lambda/control-plane"
  output_path = "${path.module}/control-plane.zip"
}

resource "aws_lambda_function" "control_plane" {
  function_name    = "agent_control_plane"
  handler          = "index.handler"
  runtime          = "nodejs22.x"
  timeout          = 300
  memory_size      = 1024
  role             = aws_iam_role.control_plane_role.arn
  filename         = data.archive_file.control_plane_zip.output_path
  source_code_hash = data.archive_file.control_plane_zip.output_base64sha256

  environment {
    variables = {
      MICROVM_IMAGE_ARN          = var.microvm_image_arn
      MICROVM_IMAGE_VERSION      = var.microvm_image_version
      MICROVM_EXECUTION_ROLE_ARN = var.execution_role_arn
      MODEL_ID                   = var.model_id
      SYSTEM_PROMPT              = var.system_prompt
      ENABLED_TOOLS              = jsonencode(var.enabled_tools)
      MAX_TURNS                  = tostring(var.max_turns)
    }
  }

  # Added in Module 5 to pass the CUSTOM_TRACING_ENABLED policy.
  tracing_config {
    mode = "Active"
  }
}

resource "aws_lambda_event_source_mapping" "queue_trigger" {
  event_source_arn = var.extraction_queue_arn
  function_name    = aws_lambda_function.control_plane.function_name
  batch_size       = 1
  depends_on       = [aws_iam_role_policy.control_plane_policy]
}