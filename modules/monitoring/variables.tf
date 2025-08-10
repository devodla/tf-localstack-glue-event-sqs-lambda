# ==============================================================================
# MONITORING MODULE VARIABLES
# ==============================================================================

variable "project_name" {
  description = "Name of the project - used for resource naming"
  type        = string
}

variable "environment" {
  description = "Environment (e.g., dev, staging, production)"
  type        = string
}

variable "tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default     = {}
}

variable "enable_encryption" {
  description = "Enable encryption for CloudWatch logs"
  type        = bool
  default     = true
}

variable "kms_key_arn" {
  description = "ARN of the KMS key for encryption"
  type        = string
  default     = ""
}

variable "log_retention_days" {
  description = "Number of days to retain CloudWatch logs"
  type        = number
  default     = 14
}

# SQS Monitoring Variables
variable "create_sqs_alarms" {
  description = "Whether to create SQS CloudWatch alarms"
  type        = bool
  default     = true
}

variable "sqs_queue_name" {
  description = "Name of the SQS queue to monitor"
  type        = string
  default     = ""
}

variable "sqs_dlq_name" {
  description = "Name of the SQS DLQ to monitor"
  type        = string
  default     = ""
}

variable "sqs_queue_depth_threshold" {
  description = "Threshold for SQS queue depth alarm"
  type        = number
  default     = 100
}

# Lambda Monitoring Variables
variable "create_lambda_alarms" {
  description = "Whether to create Lambda CloudWatch alarms"
  type        = bool
  default     = true
}

variable "lambda_function_name" {
  description = "Name of the Lambda function to monitor"
  type        = string
  default     = ""
}

variable "lambda_duration_threshold" {
  description = "Threshold for Lambda duration alarm (milliseconds)"
  type        = number
  default     = 30000
}

variable "lambda_error_threshold" {
  description = "Threshold for Lambda error alarm"
  type        = number
  default     = 5
}

# EventBridge Monitoring Variables
variable "create_eventbridge_alarms" {
  description = "Whether to create EventBridge CloudWatch alarms"
  type        = bool
  default     = true
}

variable "eventbridge_rule_name" {
  description = "Name of the EventBridge rule to monitor"
  type        = string
  default     = ""
}

# Dashboard and Notifications
variable "create_dashboard" {
  description = "Whether to create a CloudWatch dashboard"
  type        = bool
  default     = true
}

variable "sns_topic_arn" {
  description = "SNS topic ARN for alarm notifications (leave empty to disable)"
  type        = string
  default     = ""
}
