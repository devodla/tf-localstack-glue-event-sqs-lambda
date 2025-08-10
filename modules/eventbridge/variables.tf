# ==============================================================================
# EVENTBRIDGE MODULE VARIABLES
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

variable "sqs_queue_arn" {
  description = "ARN of the target SQS queue"
  type        = string
}

variable "glue_database_names" {
  description = "List of Glue database names to filter events (empty list means all databases)"
  type        = list(string)
  default     = []
}

variable "glue_table_names" {
  description = "List of Glue table names to filter events (empty list means all tables)"
  type        = list(string)
  default     = []
}
