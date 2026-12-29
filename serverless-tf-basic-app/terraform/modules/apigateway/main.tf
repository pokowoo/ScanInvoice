data "aws_region" "current" {}
data "aws_caller_identity" "current" {}

resource "aws_api_gateway_rest_api" "api" {
  name = "InvoiceAgentAPI"
  body = file("${path.root}/../api-specs/v1/api-definition.yaml")
}

data "aws_api_gateway_resource" "documents" {
  rest_api_id = aws_api_gateway_rest_api.api.id
  path        = "/documents"
}

# Send the request body straight to SQS as a SendMessage call.
resource "aws_api_gateway_integration" "sqs" {
  rest_api_id             = aws_api_gateway_rest_api.api.id
  resource_id             = data.aws_api_gateway_resource.documents.id
  http_method             = "POST"
  type                    = "AWS"
  integration_http_method = "POST"
  uri                     = "arn:aws:apigateway:${data.aws_region.current.name}:sqs:path/${data.aws_caller_identity.current.account_id}/${var.extraction_queue_name}"
  credentials             = aws_iam_role.api_to_sqs.arn
  request_parameters      = { "integration.request.header.Content-Type" = "'application/x-www-form-urlencoded'" }
  request_templates       = { "application/json" = "Action=SendMessage&MessageBody=$input.body" }
}

resource "aws_api_gateway_integration_response" "ok" {
  rest_api_id        = aws_api_gateway_rest_api.api.id
  resource_id        = data.aws_api_gateway_resource.documents.id
  http_method        = "POST"
  status_code        = "200"
  response_templates = { "application/json" = "{\"messageId\": \"$input.path('$.SendMessageResponse.SendMessageResult.MessageId')\"}" }
  depends_on         = [aws_api_gateway_integration.sqs]
}

resource "aws_api_gateway_deployment" "this" {
  rest_api_id = aws_api_gateway_rest_api.api.id
  triggers    = { redeploy = sha1(jsonencode([aws_api_gateway_rest_api.api.body, aws_api_gateway_integration.sqs.request_templates, aws_api_gateway_integration_response.ok.response_templates])) }
  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_api_gateway_stage" "prod" {
  rest_api_id   = aws_api_gateway_rest_api.api.id
  deployment_id = aws_api_gateway_deployment.this.id
  stage_name    = "prod"
}

# The only thing API Gateway may do is send messages to this one queue.
resource "aws_iam_role" "api_to_sqs" {
  name                 = "api_gateway_sqs_role"
  permissions_boundary = var.permissions_boundary_arn
  assume_role_policy = jsonencode({
    Version   = "2012-10-17",
    Statement = [{ Effect = "Allow", Principal = { Service = "apigateway.amazonaws.com" }, Action = "sts:AssumeRole" }]
  })
}

resource "aws_iam_role_policy" "api_to_sqs" {
  role = aws_iam_role.api_to_sqs.id
  policy = jsonencode({
    Version   = "2012-10-17",
    Statement = [{ Effect = "Allow", Action = "sqs:SendMessage", Resource = var.extraction_queue_arn }]
  })
}