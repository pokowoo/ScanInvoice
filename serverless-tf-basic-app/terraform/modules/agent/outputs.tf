output "image_arn" { value = awscc_lambda_microvm_image.agent.image_arn }
output "image_version" { value = awscc_lambda_microvm_image.agent.latest_active_image_version }
output "execution_role_arn" { value = aws_iam_role.execution_role.arn }