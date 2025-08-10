# ==============================================================================
# KMS MODULE OUTPUTS
# ==============================================================================

output "kms_key_id" {
  description = "ID of the KMS key for SQS encryption"
  value       = aws_kms_key.sqs_key.key_id
}

output "kms_key_arn" {
  description = "ARN of the KMS key for SQS encryption"
  value       = aws_kms_key.sqs_key.arn
}

output "kms_key_alias" {
  description = "Alias of the KMS key for SQS encryption"
  value       = aws_kms_alias.sqs_key_alias.name
}
