# ==============================================================================
# MONITORING MODULE OUTPUTS
# ==============================================================================

output "monitoring_log_group_name" {
  description = "Name of the CloudWatch log group for monitoring"
  value       = aws_cloudwatch_log_group.monitoring_log_group.name
}

output "monitoring_log_group_arn" {
  description = "ARN of the CloudWatch log group for monitoring"
  value       = aws_cloudwatch_log_group.monitoring_log_group.arn
}

output "sqs_queue_depth_alarm_arn" {
  description = "ARN of the SQS queue depth alarm"
  value       = var.create_sqs_alarms ? aws_cloudwatch_metric_alarm.sqs_queue_depth[0].arn : null
}

output "sqs_dlq_messages_alarm_arn" {
  description = "ARN of the SQS DLQ messages alarm"
  value       = var.create_sqs_alarms ? aws_cloudwatch_metric_alarm.sqs_dlq_messages[0].arn : null
}

output "lambda_duration_alarm_arn" {
  description = "ARN of the Lambda duration alarm"
  value       = var.create_lambda_alarms ? aws_cloudwatch_metric_alarm.lambda_duration[0].arn : null
}

output "lambda_errors_alarm_arn" {
  description = "ARN of the Lambda errors alarm"
  value       = var.create_lambda_alarms ? aws_cloudwatch_metric_alarm.lambda_errors[0].arn : null
}

output "eventbridge_invocations_alarm_arn" {
  description = "ARN of the EventBridge invocations alarm"
  value       = var.create_eventbridge_alarms ? aws_cloudwatch_metric_alarm.eventbridge_invocations[0].arn : null
}

output "dashboard_url" {
  description = "URL of the CloudWatch dashboard"
  value       = var.create_dashboard ? "https://${data.aws_region.current.name}.console.aws.amazon.com/cloudwatch/home?region=${data.aws_region.current.name}#dashboards:name=${aws_cloudwatch_dashboard.main_dashboard[0].dashboard_name}" : null
}

output "created_alarms" {
  description = "List of created alarm names"
  value = compact([
    var.create_sqs_alarms ? aws_cloudwatch_metric_alarm.sqs_queue_depth[0].alarm_name : "",
    var.create_sqs_alarms ? aws_cloudwatch_metric_alarm.sqs_dlq_messages[0].alarm_name : "",
    var.create_lambda_alarms ? aws_cloudwatch_metric_alarm.lambda_duration[0].alarm_name : "",
    var.create_lambda_alarms ? aws_cloudwatch_metric_alarm.lambda_errors[0].alarm_name : "",
    var.create_eventbridge_alarms ? aws_cloudwatch_metric_alarm.eventbridge_invocations[0].alarm_name : ""
  ])
}
