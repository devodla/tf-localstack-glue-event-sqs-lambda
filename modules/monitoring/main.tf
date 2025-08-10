# ==============================================================================
# MONITORING MODULE - CLOUDWATCH ALARMS AND DASHBOARDS
# ==============================================================================

# CloudWatch Log Group for additional monitoring
resource "aws_cloudwatch_log_group" "monitoring_log_group" {
  name              = "/aws/monitoring/${var.project_name}"
  retention_in_days = var.log_retention_days

  kms_key_id = var.enable_encryption ? var.kms_key_arn : null

  tags = merge(var.tags, {
    Name        = "${var.project_name}-monitoring-logs"
    Purpose     = "MonitoringLogs"
    Environment = var.environment
    Module      = "monitoring"
  })
}

# SQS Queue Depth Alarm
resource "aws_cloudwatch_metric_alarm" "sqs_queue_depth" {
  count = var.create_sqs_alarms ? 1 : 0

  alarm_name          = "${var.project_name}-sqs-queue-depth"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "ApproximateNumberOfVisibleMessages"
  namespace           = "AWS/SQS"
  period              = "300"
  statistic           = "Average"
  threshold           = var.sqs_queue_depth_threshold
  alarm_description   = "This metric monitors SQS queue depth"
  alarm_actions       = var.sns_topic_arn != "" ? [var.sns_topic_arn] : []

  dimensions = {
    QueueName = var.sqs_queue_name
  }

  tags = merge(var.tags, {
    Name        = "${var.project_name}-sqs-queue-depth-alarm"
    Purpose     = "SQSMonitoring"
    Environment = var.environment
    Module      = "monitoring"
  })
}

# SQS Dead Letter Queue Alarm
resource "aws_cloudwatch_metric_alarm" "sqs_dlq_messages" {
  count = var.create_sqs_alarms ? 1 : 0

  alarm_name          = "${var.project_name}-sqs-dlq-messages"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "1"
  metric_name         = "ApproximateNumberOfVisibleMessages"
  namespace           = "AWS/SQS"
  period              = "300"
  statistic           = "Average"
  threshold           = "0"
  alarm_description   = "This metric monitors messages in DLQ"
  alarm_actions       = var.sns_topic_arn != "" ? [var.sns_topic_arn] : []

  dimensions = {
    QueueName = var.sqs_dlq_name
  }

  tags = merge(var.tags, {
    Name        = "${var.project_name}-sqs-dlq-alarm"
    Purpose     = "DLQMonitoring"
    Environment = var.environment
    Module      = "monitoring"
  })
}

# Lambda Function Duration Alarm
resource "aws_cloudwatch_metric_alarm" "lambda_duration" {
  count = var.create_lambda_alarms ? 1 : 0

  alarm_name          = "${var.project_name}-lambda-duration"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "Duration"
  namespace           = "AWS/Lambda"
  period              = "300"
  statistic           = "Average"
  threshold           = var.lambda_duration_threshold
  alarm_description   = "This metric monitors Lambda function duration"
  alarm_actions       = var.sns_topic_arn != "" ? [var.sns_topic_arn] : []

  dimensions = {
    FunctionName = var.lambda_function_name
  }

  tags = merge(var.tags, {
    Name        = "${var.project_name}-lambda-duration-alarm"
    Purpose     = "LambdaMonitoring"
    Environment = var.environment
    Module      = "monitoring"
  })
}

# Lambda Function Error Rate Alarm
resource "aws_cloudwatch_metric_alarm" "lambda_errors" {
  count = var.create_lambda_alarms ? 1 : 0

  alarm_name          = "${var.project_name}-lambda-errors"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "Errors"
  namespace           = "AWS/Lambda"
  period              = "300"
  statistic           = "Sum"
  threshold           = var.lambda_error_threshold
  alarm_description   = "This metric monitors Lambda function errors"
  alarm_actions       = var.sns_topic_arn != "" ? [var.sns_topic_arn] : []

  dimensions = {
    FunctionName = var.lambda_function_name
  }

  tags = merge(var.tags, {
    Name        = "${var.project_name}-lambda-errors-alarm"
    Purpose     = "LambdaMonitoring"
    Environment = var.environment
    Module      = "monitoring"
  })
}

# EventBridge Rule Invocations Alarm
resource "aws_cloudwatch_metric_alarm" "eventbridge_invocations" {
  count = var.create_eventbridge_alarms ? 1 : 0

  alarm_name          = "${var.project_name}-eventbridge-invocations"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = "3"
  metric_name         = "SuccessfulInvocations"
  namespace           = "AWS/Events"
  period              = "3600" # 1 hour
  statistic           = "Sum"
  threshold           = "1"
  alarm_description   = "This metric monitors EventBridge rule invocations"
  alarm_actions       = var.sns_topic_arn != "" ? [var.sns_topic_arn] : []
  treat_missing_data  = "notBreaching"

  dimensions = {
    RuleName = var.eventbridge_rule_name
  }

  tags = merge(var.tags, {
    Name        = "${var.project_name}-eventbridge-invocations-alarm"
    Purpose     = "EventBridgeMonitoring"
    Environment = var.environment
    Module      = "monitoring"
  })
}

# CloudWatch Dashboard
resource "aws_cloudwatch_dashboard" "main_dashboard" {
  count = var.create_dashboard ? 1 : 0

  dashboard_name = "${var.project_name}-dashboard"

  dashboard_body = jsonencode({
    widgets = [
      {
        type   = "metric"
        x      = 0
        y      = 0
        width  = 12
        height = 6

        properties = {
          metrics = [
            ["AWS/SQS", "ApproximateNumberOfVisibleMessages", "QueueName", var.sqs_queue_name],
            [".", "ApproximateNumberOfVisibleMessages", "QueueName", var.sqs_dlq_name]
          ]
          view    = "timeSeries"
          stacked = false
          region  = data.aws_region.current.name
          title   = "SQS Queue Metrics"
          period  = 300
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 6
        width  = 12
        height = 6

        properties = {
          metrics = [
            ["AWS/Lambda", "Duration", "FunctionName", var.lambda_function_name],
            [".", "Errors", ".", "."],
            [".", "Invocations", ".", "."]
          ]
          view    = "timeSeries"
          stacked = false
          region  = data.aws_region.current.name
          title   = "Lambda Function Metrics"
          period  = 300
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 12
        width  = 12
        height = 6

        properties = {
          metrics = [
            ["AWS/Events", "SuccessfulInvocations", "RuleName", var.eventbridge_rule_name],
            [".", "FailedInvocations", ".", "."]
          ]
          view    = "timeSeries"
          stacked = false
          region  = data.aws_region.current.name
          title   = "EventBridge Rule Metrics"
          period  = 300
        }
      }
    ]
  })
}

# Data source for current region
data "aws_region" "current" {}
