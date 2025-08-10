# ==============================================================================
# LAMBDA MODULE OUTPUTS
# ==============================================================================

output "lambda_function_name" {
  description = "Name of the Lambda function"
  value       = aws_lambda_function.glue_event_processor.function_name
}

output "lambda_function_arn" {
  description = "ARN of the Lambda function"
  value       = aws_lambda_function.glue_event_processor.arn
}

output "lambda_function_invoke_arn" {
  description = "Invoke ARN of the Lambda function"
  value       = aws_lambda_function.glue_event_processor.invoke_arn
}

output "lambda_role_arn" {
  description = "ARN of the Lambda IAM role"
  value       = aws_iam_role.lambda_role.arn
}

output "event_source_mapping_uuid" {
  description = "UUID of the Lambda event source mapping"
  value       = var.create_event_source_mapping ? aws_lambda_event_source_mapping.sqs_lambda_trigger[0].uuid : null
}
