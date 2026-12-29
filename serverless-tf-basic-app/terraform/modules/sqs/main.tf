resource "aws_sqs_queue" "dead_letters" {
  name = "extraction_queue_dlq"
}

resource "aws_sqs_queue" "extraction_queue" {
  name                       = "extraction_queue"
  sqs_managed_sse_enabled    = true
  visibility_timeout_seconds = 1800
  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.dead_letters.arn
    maxReceiveCount     = 2
  })
}

output "extraction_queue_arn" { value = aws_sqs_queue.extraction_queue.arn }
output "extraction_queue_name" { value = aws_sqs_queue.extraction_queue.name }