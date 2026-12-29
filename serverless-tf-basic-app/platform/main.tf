resource "aws_codecommit_repository" "app" {
  repository_name = "invoice-agent"
  default_branch  = "main"
}

output "repository_clone_url" { value = aws_codecommit_repository.app.clone_url_http }
resource "aws_codebuild_project" "pipeline" {
  name          = "invoice-agent-pipeline"
  service_role  = data.aws_iam_role.codebuild.arn
  build_timeout = 30
  artifacts { type = "NO_ARTIFACTS" }

  source {
    type      = "CODECOMMIT"
    location  = aws_codecommit_repository.app.clone_url_http
    buildspec = "platform/buildspec.yml"
  }
  source_version = "refs/heads/main"

  environment {
    compute_type = "BUILD_GENERAL1_SMALL"
    image        = "aws/codebuild/amazonlinux-x86_64-standard:5.0"
    type         = "LINUX_CONTAINER"
  }
}

# Created by the workshop's IDE template with the same scoped permissions as your IDE.
data "aws_iam_role" "codebuild" {
  name = "invoice-agent-codebuild-role"
}
resource "aws_cloudwatch_event_rule" "push_to_main" {
  name = "invoice-agent-push-to-main"
  event_pattern = jsonencode({
    source        = ["aws.codecommit"],
    "detail-type" = ["CodeCommit Repository State Change"],
    resources     = [aws_codecommit_repository.app.arn],
    detail        = { event = ["referenceCreated", "referenceUpdated"], referenceType = ["branch"], referenceName = ["main"] }
  })
}

resource "aws_cloudwatch_event_target" "codebuild" {
  rule     = aws_cloudwatch_event_rule.push_to_main.name
  arn      = aws_codebuild_project.pipeline.arn
  role_arn = aws_iam_role.eventbridge.arn
}

resource "aws_iam_role" "eventbridge" {
  name                 = "invoice-agent-eventbridge-role"
  permissions_boundary = local.permissions_boundary_arn
  assume_role_policy = jsonencode({
    Version   = "2012-10-17",
    Statement = [{ Effect = "Allow", Principal = { Service = "events.amazonaws.com" }, Action = "sts:AssumeRole" }]
  })
}

resource "aws_iam_role_policy" "eventbridge" {
  role = aws_iam_role.eventbridge.id
  policy = jsonencode({
    Version   = "2012-10-17",
    Statement = [{ Effect = "Allow", Action = ["codebuild:StartBuild"], Resource = [aws_codebuild_project.pipeline.arn] }]
  })
}