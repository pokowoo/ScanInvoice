output "src_bucket_id" { value = aws_s3_bucket.src_bucket.id }
output "src_bucket_arn" { value = aws_s3_bucket.src_bucket.arn }
output "artifact_bucket_id" { value = aws_s3_bucket.artifact_bucket.id }
output "artifact_bucket_arn" { value = aws_s3_bucket.artifact_bucket.arn }
output "table_name" { value = aws_dynamodb_table.address_records.name }
output "table_arn" { value = aws_dynamodb_table.address_records.arn }