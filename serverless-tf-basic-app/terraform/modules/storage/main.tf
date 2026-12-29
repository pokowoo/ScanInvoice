resource "aws_s3_bucket" "src_bucket" {
  bucket = "src-bucket-${var.suffix}"
}

resource "aws_s3_bucket" "artifact_bucket" {
  bucket = "artifact-bucket-${var.suffix}"
}

resource "aws_dynamodb_table" "address_records" {
  name         = "address-records-${var.suffix}"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "documentId"

  attribute {
    name = "documentId"
    type = "S"
  }
}
