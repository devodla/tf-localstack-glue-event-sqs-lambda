# ==============================================================================
# TERRAFORM VARIABLES - MODULAR ARCHITECTURE
# ==============================================================================

# ==============================================================================
# PROVIDER CONFIGURATION
# ==============================================================================

variable "aws_region" {
  description = "AWS region to deploy resources"
  type        = string
  default     = "us-east-1"
}

variable "use_localstack" {
  description = "Whether to use LocalStack for local development"
  type        = bool
  default     = true
}

variable "aws_access_key" {
  description = "AWS access key (only used when not using LocalStack)"
  type        = string
  default     = ""
  sensitive   = true
}

variable "aws_secret_key" {
  description = "AWS secret key (only used when not using LocalStack)"
  type        = string
  default     = ""
  sensitive   = true
}

# ==============================================================================
# PROJECT CONFIGURATION
# ==============================================================================

variable "project_name" {
  description = "Name of the project - used for resource naming"
  type        = string
  default     = "glue-partition-processor"

  validation {
    condition     = can(regex("^[a-z0-9-]+$", var.project_name))
    error_message = "Project name must contain only lowercase letters, numbers, and hyphens."
  }
}

variable "environment" {
  description = "Environment (e.g., dev, staging, production)"
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "production"], var.environment)
    error_message = "Environment must be one of: dev, staging, production."
  }
}

variable "additional_tags" {
  description = "Additional tags to apply to all resources"
  type        = map(string)
  default     = {}
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}

# ==============================================================================
# MODULE CONTROL VARIABLES - PHASED DEPLOYMENT
# ==============================================================================

variable "create_lambda_resources" {
  description = "Whether to create Lambda function and related resources"
  type        = bool
  default     = false
}

variable "create_lambda_event_source_mapping" {
  description = "Whether to create the event source mapping between SQS and Lambda"
  type        = bool
  default     = false
}

variable "create_glue_resources" {
  description = "Whether to create Glue database and table for testing"
  type        = bool
  default     = true
}

variable "create_sample_partitions" {
  description = "Whether to create sample Glue partitions for testing"
  type        = bool
  default     = true
}

variable "create_monitoring_resources" {
  description = "Whether to create CloudWatch monitoring resources"
  type        = bool
  default     = false
}

variable "enable_monitoring_encryption" {
  description = "Whether to enable encryption for monitoring logs"
  type        = bool
  default     = true
}

# ==============================================================================
# SQS CONFIGURATION
# ==============================================================================

variable "sqs_visibility_timeout" {
  description = "SQS visibility timeout in seconds"
  type        = number
  default     = 300

  validation {
    condition     = var.sqs_visibility_timeout >= 0 && var.sqs_visibility_timeout <= 43200
    error_message = "SQS visibility timeout must be between 0 and 43200 seconds."
  }
}

variable "sqs_message_retention" {
  description = "SQS message retention period in seconds"
  type        = number
  default     = 1209600 # 14 days

  validation {
    condition     = var.sqs_message_retention >= 60 && var.sqs_message_retention <= 1209600
    error_message = "SQS message retention must be between 60 and 1209600 seconds."
  }
}

variable "sqs_max_receive_count" {
  description = "Maximum number of times a message can be received before moving to DLQ"
  type        = number
  default     = 3

  validation {
    condition     = var.sqs_max_receive_count >= 1 && var.sqs_max_receive_count <= 1000
    error_message = "SQS max receive count must be between 1 and 1000."
  }
}

variable "sqs_receive_wait_time_seconds" {
  description = "The time for which a ReceiveMessage call waits for a message to arrive"
  type        = number
  default     = 20

  validation {
    condition     = var.sqs_receive_wait_time_seconds >= 0 && var.sqs_receive_wait_time_seconds <= 20
    error_message = "SQS receive wait time must be between 0 and 20 seconds."
  }
}

variable "sqs_visibility_timeout_seconds" {
  description = "The visibility timeout for messages in seconds"
  type        = number
  default     = 180

  validation {
    condition     = var.sqs_visibility_timeout_seconds >= 0 && var.sqs_visibility_timeout_seconds <= 43200
    error_message = "SQS visibility timeout must be between 0 and 43200 seconds."
  }
}

variable "dlq_message_retention_seconds" {
  description = "Message retention period for dead letter queue in seconds"
  type        = number
  default     = 1209600 # 14 days

  validation {
    condition     = var.dlq_message_retention_seconds >= 60 && var.dlq_message_retention_seconds <= 1209600
    error_message = "DLQ message retention must be between 60 seconds and 14 days."
  }
}

variable "main_queue_message_retention_seconds" {
  description = "Message retention period for main queue in seconds"
  type        = number
  default     = 345600 # 4 days

  validation {
    condition     = var.main_queue_message_retention_seconds >= 60 && var.main_queue_message_retention_seconds <= 1209600
    error_message = "Main queue message retention must be between 60 seconds and 14 days."
  }
}

variable "kms_data_key_reuse_period_seconds" {
  description = "The length of time for which KMS can reuse a data key"
  type        = number
  default     = 300 # 5 minutes

  validation {
    condition     = var.kms_data_key_reuse_period_seconds >= 60 && var.kms_data_key_reuse_period_seconds <= 86400
    error_message = "KMS data key reuse period must be between 60 seconds and 24 hours."
  }
}

# ==============================================================================
# LAMBDA CONFIGURATION
# ==============================================================================

variable "lambda_source_path" {
  description = "Path to the Lambda function source code file"
  type        = string
  default     = "./lambda/handler.py"
}

variable "lambda_runtime" {
  description = "Lambda runtime version"
  type        = string
  default     = "python3.11"

  validation {
    condition     = contains(["python3.8", "python3.9", "python3.10", "python3.11", "python3.12"], var.lambda_runtime)
    error_message = "Lambda runtime must be a supported Python version."
  }
}

variable "lambda_timeout" {
  description = "Lambda function timeout in seconds"
  type        = number
  default     = 60

  validation {
    condition     = var.lambda_timeout >= 1 && var.lambda_timeout <= 900
    error_message = "Lambda timeout must be between 1 and 900 seconds."
  }
}

variable "lambda_memory_size" {
  description = "Lambda function memory size in MB"
  type        = number
  default     = 256

  validation {
    condition     = var.lambda_memory_size >= 128 && var.lambda_memory_size <= 10240
    error_message = "Lambda memory size must be between 128 and 10240 MB."
  }
}

variable "lambda_log_level" {
  description = "Lambda function log level"
  type        = string
  default     = "INFO"

  validation {
    condition     = contains(["DEBUG", "INFO", "WARNING", "ERROR", "CRITICAL"], var.lambda_log_level)
    error_message = "Lambda log level must be one of: DEBUG, INFO, WARNING, ERROR, CRITICAL."
  }
}

variable "lambda_log_retention_days" {
  description = "Number of days to retain Lambda function logs"
  type        = number
  default     = 14

  validation {
    condition     = contains([1, 3, 5, 7, 14, 30, 60, 90, 120, 150, 180, 365, 400, 545, 731, 1827, 3653], var.lambda_log_retention_days)
    error_message = "Lambda log retention days must be a valid CloudWatch log retention period."
  }
}

variable "lambda_batch_size" {
  description = "Maximum number of records to process in a single Lambda invocation"
  type        = number
  default     = 10

  validation {
    condition     = var.lambda_batch_size >= 1 && var.lambda_batch_size <= 10000
    error_message = "Lambda batch size must be between 1 and 10000."
  }
}

variable "lambda_batching_window" {
  description = "Maximum amount of time to gather records before invoking Lambda"
  type        = number
  default     = 5

  validation {
    condition     = var.lambda_batching_window >= 0 && var.lambda_batching_window <= 300
    error_message = "Lambda batching window must be between 0 and 300 seconds."
  }
}

variable "lambda_max_concurrency" {
  description = "Maximum number of concurrent Lambda function instances"
  type        = number
  default     = 100

  validation {
    condition     = var.lambda_max_concurrency >= 2 && var.lambda_max_concurrency <= 1000
    error_message = "Lambda max concurrency must be between 2 and 1000."
  }
}

# ==============================================================================
# EVENT FILTERING CONFIGURATION
# ==============================================================================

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

# ==============================================================================
# GLUE TESTING CONFIGURATION
# ==============================================================================

variable "glue_database_name" {
  description = "Name of the Glue database for testing (leave empty to use project_name-database)"
  type        = string
  default     = ""
}

variable "glue_table_name" {
  description = "Name of the Glue table for testing"
  type        = string
  default     = "sales_data"
}

# ==============================================================================
# MONITORING CONFIGURATION
# ==============================================================================

variable "create_sqs_alarms" {
  description = "Whether to create SQS CloudWatch alarms"
  type        = bool
  default     = true
}

variable "create_lambda_alarms" {
  description = "Whether to create Lambda CloudWatch alarms"
  type        = bool
  default     = true
}

variable "create_eventbridge_alarms" {
  description = "Whether to create EventBridge CloudWatch alarms"
  type        = bool
  default     = true
}

variable "create_cloudwatch_dashboard" {
  description = "Whether to create a CloudWatch dashboard"
  type        = bool
  default     = true
}

variable "sqs_alarm_queue_depth_threshold" {
  description = "Threshold for SQS queue depth alarm"
  type        = number
  default     = 100
}

variable "lambda_alarm_duration_threshold" {
  description = "Threshold for Lambda duration alarm (milliseconds)"
  type        = number
  default     = 30000
}

variable "lambda_alarm_error_threshold" {
  description = "Threshold for Lambda error alarm"
  type        = number
  default     = 5
}

variable "sns_topic_arn" {
  description = "SNS topic ARN for alarm notifications (leave empty to disable notifications)"
  type        = string
  default     = ""
}
