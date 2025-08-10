# ==============================================================================
# SQS MODULE VARIABLES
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

variable "kms_key_arn" {
  description = "ARN of the KMS key for SQS encryption"
  type        = string
}

variable "account_id" {
  description = "AWS Account ID for SQS queue policy"
  type        = string
}

variable "visibility_timeout_seconds" {
  description = "Visibility timeout for messages in the main queue"
  type        = number
  default     = 300
}

variable "message_retention_seconds" {
  description = "Number of seconds SQS retains a message in the main queue"
  type        = number
  default     = 1209600 # 14 days
}

variable "max_receive_count" {
  description = "Maximum number of times a message can be received before moving to DLQ"
  type        = number
  default     = 3
}

# Additional variables needed by main.tf
variable "dlq_message_retention_seconds" {
  description = "Number of seconds SQS retains a message in the DLQ"
  type        = number
  default     = 1209600 # 14 days
}

variable "sqs_receive_wait_time_seconds" {
  description = "Wait time for SQS receive message calls"
  type        = number
  default     = 20
}

variable "sqs_visibility_timeout_seconds" {
  description = "Visibility timeout for DLQ messages"
  type        = number
  default     = 30
}

variable "main_queue_message_retention_seconds" {
  description = "Number of seconds SQS retains a message in the main queue"
  type        = number
  default     = 1209600 # 14 days
}

variable "lambda_timeout" {
  description = "Lambda function timeout in seconds (used for calculating visibility timeout)"
  type        = number
  default     = 60
}

variable "kms_data_key_reuse_period_seconds" {
  description = "KMS data key reuse period for SQS encryption"
  type        = number
  default     = 300
}
