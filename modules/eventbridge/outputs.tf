# ==============================================================================
# EVENTBRIDGE MODULE OUTPUTS
# ==============================================================================

output "eventbridge_rule_name" {
  description = "Name of the EventBridge rule"
  value       = aws_cloudwatch_event_rule.glue_partition_events.name
}

output "eventbridge_rule_arn" {
  description = "ARN of the EventBridge rule"
  value       = aws_cloudwatch_event_rule.glue_partition_events.arn
}
