# ==============================================================================
# LAMBDA MODULE VARIABLES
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

variable "lambda_source_path" {
  description = "Path to the Lambda source code directory"
  type        = string
}

variable "lambda_runtime" {
  description = "Lambda runtime version"
  type        = string
  default     = "python3.11"
}

variable "lambda_timeout" {
  description = "Lambda function timeout in seconds"
  type        = number
  default     = 60
}

variable "lambda_memory_size" {
  description = "Lambda function memory size in MB"
  type        = number
  default     = 256
}

variable "lambda_log_level" {
  description = "Lambda function log level"
  type        = string
  default     = "INFO"
}

variable "lambda_log_retention_days" {
  description = "Number of days to retain Lambda function logs"
  type        = number
  default     = 14
}

variable "sqs_queue_arn" {
  description = "ARN of the SQS queue"
  type        = string
}

variable "sqs_queue_url" {
  description = "URL of the SQS queue"
  type        = string
}

variable "kms_key_arn" {
  description = "ARN of the KMS key for encryption"
  type        = string
}

variable "create_event_source_mapping" {
  description = "Whether to create the event source mapping between SQS and Lambda"
  type        = bool
  default     = false
}

variable "lambda_batch_size" {
  description = "Maximum number of records to process in a single Lambda invocation"
  type        = number
  default     = 10
}

variable "lambda_batching_window" {
  description = "Maximum amount of time to gather records before invoking Lambda"
  type        = number
  default     = 5
}

variable "lambda_max_concurrency" {
  description = "Maximum number of concurrent Lambda function instances"
  type        = number
  default     = 100
}

# Additional variables needed by main.tf
variable "glue_database_name" {
  description = "Name of the Glue database (for environment variable)"
  type        = string
  default     = ""
}

variable "lambda_maximum_batching_window_seconds" {
  description = "Maximum amount of time to gather records before invoking Lambda"
  type        = number
  default     = 5
}

variable "lambda_maximum_record_age_seconds" {
  description = "Maximum age of a record that Lambda sends to a function for processing"
  type        = number
  default     = 604800 # 7 days
}

variable "lambda_parallelization_factor" {
  description = "Number of concurrent executions per shard"
  type        = number
  default     = 1
}
