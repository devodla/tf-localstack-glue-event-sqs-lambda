# ==============================================================================
# MAIN TERRAFORM OUTPUTS - MODULAR ARCHITECTURE
# ==============================================================================

# ==============================================================================
# KMS OUTPUTS
# ==============================================================================

output "kms_key_arn" {
  description = "ARN of the KMS key"
  value       = module.kms.kms_key_arn
  sensitive   = false
}

output "kms_key_id" {
  description = "ID of the KMS key"
  value       = module.kms.kms_key_id
  sensitive   = false
}

output "kms_key_alias" {
  description = "Alias of the KMS key"
  value       = module.kms.kms_key_alias
  sensitive   = false
}

# ==============================================================================
# SQS OUTPUTS
# ==============================================================================

output "sqs_queue_url" {
  description = "URL of the main SQS queue"
  value       = module.sqs.sqs_queue_url
}

output "sqs_queue_arn" {
  description = "ARN of the main SQS queue"
  value       = module.sqs.sqs_queue_arn
}

output "sqs_queue_name" {
  description = "Name of the main SQS queue"
  value       = module.sqs.sqs_queue_name
}

output "sqs_dlq_url" {
  description = "URL of the Dead Letter Queue"
  value       = module.sqs.sqs_dlq_url
}

output "sqs_dlq_arn" {
  description = "ARN of the Dead Letter Queue"
  value       = module.sqs.sqs_dlq_arn
}

output "sqs_dlq_name" {
  description = "Name of the Dead Letter Queue"
  value       = module.sqs.sqs_dlq_name
}

# ==============================================================================
# EVENTBRIDGE OUTPUTS
# ==============================================================================

output "eventbridge_rule_arn" {
  description = "ARN of the EventBridge rule"
  value       = module.eventbridge.eventbridge_rule_arn
}

output "eventbridge_rule_name" {
  description = "Name of the EventBridge rule"
  value       = module.eventbridge.eventbridge_rule_name
}

# ==============================================================================
# LAMBDA OUTPUTS
# ==============================================================================

output "lambda_function_arn" {
  description = "ARN of the Lambda function"
  value       = var.create_lambda_resources ? module.lambda[0].lambda_function_arn : null
}

output "lambda_function_name" {
  description = "Name of the Lambda function"
  value       = var.create_lambda_resources ? module.lambda[0].lambda_function_name : null
}

output "lambda_role_arn" {
  description = "ARN of the Lambda execution role"
  value       = var.create_lambda_resources ? module.lambda[0].lambda_role_arn : null
}

output "lambda_event_source_mapping_uuid" {
  description = "UUID of the Lambda event source mapping"
  value       = var.create_lambda_resources ? module.lambda[0].event_source_mapping_uuid : null
}

# ==============================================================================
# GLUE OUTPUTS (CONDITIONAL)
# ==============================================================================

output "glue_database_name" {
  description = "Name of the Glue database"
  value       = var.create_glue_resources ? module.glue[0].glue_database_name : null
}

output "glue_database_arn" {
  description = "ARN of the Glue database"
  value       = var.create_glue_resources ? module.glue[0].glue_database_arn : null
}

output "glue_table_name" {
  description = "Name of the Glue table"
  value       = var.create_glue_resources ? module.glue[0].glue_table_name : null
}

output "glue_table_arn" {
  description = "ARN of the Glue table"
  value       = var.create_glue_resources ? module.glue[0].glue_table_arn : null
}

output "s3_data_bucket_name" {
  description = "Name of the S3 bucket storing Glue table data"
  value       = var.create_glue_resources ? module.glue[0].s3_data_bucket_name : null
}

output "s3_data_bucket_arn" {
  description = "ARN of the S3 bucket storing Glue table data"
  value       = var.create_glue_resources ? module.glue[0].s3_data_bucket_arn : null
}

# ==============================================================================
# MONITORING OUTPUTS (CONDITIONAL)
# ==============================================================================

output "monitoring_log_group_name" {
  description = "Name of the monitoring CloudWatch log group"
  value       = var.create_monitoring_resources ? module.monitoring[0].monitoring_log_group_name : null
}

output "cloudwatch_dashboard_url" {
  description = "URL of the CloudWatch dashboard"
  value = var.create_monitoring_resources && var.create_cloudwatch_dashboard ? (
    "https://${data.aws_region.current.name}.console.aws.amazon.com/cloudwatch/home?region=${data.aws_region.current.name}#dashboards:name=${var.project_name}-${var.environment}-dashboard"
  ) : null
}

# ==============================================================================
# HELPFUL INFORMATION
# ==============================================================================

output "deployment_summary" {
  description = "Summary of deployed resources"
  value = {
    project_name     = var.project_name
    environment      = var.environment
    aws_region       = var.aws_region
    using_localstack = var.use_localstack

    # Phase status
    lambda_event_source_mapping_enabled = var.create_lambda_event_source_mapping
    glue_resources_created              = var.create_glue_resources
    monitoring_resources_created        = var.create_monitoring_resources

    # Core resources
    kms_key_created          = true
    sqs_queues_created       = true
    eventbridge_rule_created = true
    lambda_function_created  = var.create_lambda_resources

    # LocalStack endpoints (if using LocalStack)
    localstack_endpoints = var.use_localstack ? {
      sqs_console        = "http://localhost:4566/_aws/sqs"
      lambda_console     = "http://localhost:4566/_aws/lambda"
      cloudwatch_console = "http://localhost:4566/_aws/cloudwatch"
    } : null
  }
}

output "testing_commands" {
  description = "Commands for testing the deployment"
  value = {
    # SQS commands
    list_queues      = "aws sqs list-queues${var.use_localstack ? " --endpoint-url=http://localhost:4566" : ""}"
    receive_messages = "aws sqs receive-message --queue-url ${module.sqs.sqs_queue_url}${var.use_localstack ? " --endpoint-url=http://localhost:4566" : ""}"

    # Lambda commands
    list_functions  = "aws lambda list-functions${var.use_localstack ? " --endpoint-url=http://localhost:4566" : ""}"
    invoke_function = var.create_lambda_resources ? "aws lambda invoke --function-name ${module.lambda[0].lambda_function_name} response.json${var.use_localstack ? " --endpoint-url=http://localhost:4566" : ""}" : "# Lambda not created - set create_lambda_resources=true"

    # EventBridge commands
    list_rules = "aws events list-rules${var.use_localstack ? " --endpoint-url=http://localhost:4566" : ""}"

    # Glue commands (if enabled)
    list_databases = var.create_glue_resources ? "aws glue get-databases${var.use_localstack ? " --endpoint-url=http://localhost:4566" : ""}" : "Glue resources not created"
    list_tables    = var.create_glue_resources ? "aws glue get-tables --database-name ${module.glue[0].glue_database_name}${var.use_localstack ? " --endpoint-url=http://localhost:4566" : ""}" : "Glue resources not created"
  }
}
