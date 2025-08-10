# ==============================================================================
# MAIN TERRAFORM CONFIGURATION - MODULAR ARCHITECTURE
# ==============================================================================

terraform {
  required_version = ">= 1.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.1"
    }
  }
}

# ==============================================================================
# PROVIDER CONFIGURATION
# ==============================================================================

provider "aws" {
  region = var.aws_region

  # LocalStack configuration for local development
  dynamic "endpoints" {
    for_each = var.use_localstack ? [1] : []
    content {
      s3         = "http://localhost:4566"
      sqs        = "http://localhost:4566"
      lambda     = "http://localhost:4566"
      events     = "http://localhost:4566"
      kms        = "http://localhost:4566"
      glue       = "http://localhost:4566"
      iam        = "http://localhost:4566"
      sts        = "http://localhost:4566"
      logs       = "http://localhost:4566"
      cloudwatch = "http://localhost:4566"
    }
  }

  # Force path-style S3 URLs for LocalStack compatibility
  s3_use_path_style = var.use_localstack ? true : false

  # Skip credential verification for LocalStack
  skip_credentials_validation = var.use_localstack
  skip_metadata_api_check     = var.use_localstack
  skip_requesting_account_id  = var.use_localstack

  # Use fake credentials for LocalStack
  access_key = var.use_localstack ? "test" : var.aws_access_key
  secret_key = var.use_localstack ? "test" : var.aws_secret_key
}

# ==============================================================================
# DATA SOURCES
# ==============================================================================

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# ==============================================================================
# LOCAL VALUES
# ==============================================================================

locals {
  # Common tags - Clean and semantic
  common_tags = merge(var.additional_tags, {
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "Terraform"
  })

  # Lambda source code path - use variable instead of hardcoded path
  lambda_source_path = var.lambda_source_path

  # Resource naming
  resource_prefix = "${var.project_name}-${var.environment}"
}

# ==============================================================================
# KMS MODULE - PHASE 1: ENCRYPTION FOUNDATION
# ==============================================================================

module "kms" {
  source = "./modules/kms"

  project_name = var.project_name
  environment  = var.environment
  tags         = local.common_tags
}

# ==============================================================================
# SQS MODULE - PHASE 2: QUEUE INFRASTRUCTURE  
# ==============================================================================

module "sqs" {
  source = "./modules/sqs"

  project_name = var.project_name
  environment  = var.environment
  tags         = local.common_tags

  # KMS configuration
  kms_key_arn = module.kms.kms_key_arn

  # Account ID for policies
  account_id = data.aws_caller_identity.current.account_id

  # Queue configuration
  sqs_visibility_timeout_seconds       = var.sqs_visibility_timeout_seconds
  main_queue_message_retention_seconds = var.main_queue_message_retention_seconds
  max_receive_count                    = var.sqs_max_receive_count
  lambda_timeout                       = var.lambda_timeout
  dlq_message_retention_seconds        = var.dlq_message_retention_seconds
  sqs_receive_wait_time_seconds        = var.sqs_receive_wait_time_seconds
  kms_data_key_reuse_period_seconds    = var.kms_data_key_reuse_period_seconds
}

# ==============================================================================
# EVENTBRIDGE MODULE - PHASE 3: EVENT ROUTING
# ==============================================================================

module "eventbridge" {
  source = "./modules/eventbridge"

  project_name = var.project_name
  environment  = var.environment
  tags         = local.common_tags

  # SQS target configuration
  sqs_queue_arn = module.sqs.sqs_queue_arn

  # Event filtering
  glue_database_names = var.glue_database_names
  glue_table_names    = var.glue_table_names
}

# ==============================================================================
# LAMBDA MODULE - PHASE 4: PROCESSING FUNCTION
# ==============================================================================

module "lambda" {
  count  = var.create_lambda_resources ? 1 : 0
  source = "./modules/lambda"

  project_name = var.project_name
  environment  = var.environment
  tags         = local.common_tags

  # Lambda configuration
  lambda_source_path        = local.lambda_source_path
  lambda_runtime            = var.lambda_runtime
  lambda_timeout            = var.lambda_timeout
  lambda_memory_size        = var.lambda_memory_size
  lambda_log_level          = var.lambda_log_level
  lambda_log_retention_days = var.lambda_log_retention_days
  lambda_batch_size         = var.lambda_batch_size
  lambda_max_concurrency    = var.lambda_max_concurrency

  # Lambda specific variables
  glue_database_name                     = var.glue_database_name != "" ? var.glue_database_name : "${var.project_name}-database"
  lambda_maximum_batching_window_seconds = var.lambda_batching_window
  lambda_maximum_record_age_seconds      = 604800 # 7 days

  # Dependencies
  sqs_queue_arn = module.sqs.sqs_queue_arn
  sqs_queue_url = module.sqs.sqs_queue_url
  kms_key_arn   = module.kms.kms_key_arn

  # Event source mapping control for phased deployment
  create_event_source_mapping = var.create_lambda_event_source_mapping
}

# ==============================================================================
# GLUE MODULE - PHASE 5: DATA CATALOG (OPTIONAL)
# ==============================================================================

module "glue" {
  count = var.create_glue_resources ? 1 : 0

  source = "./modules/glue"

  project_name = var.project_name
  environment  = var.environment
  tags         = local.common_tags

  # Glue configuration
  glue_database_name       = var.glue_database_name
  glue_table_name          = var.glue_table_name
  create_sample_partitions = var.create_sample_partitions
}

# ==============================================================================
# MONITORING MODULE - PHASE 6: OBSERVABILITY (OPTIONAL)
# ==============================================================================

module "monitoring" {
  count = var.create_monitoring_resources ? 1 : 0

  source = "./modules/monitoring"

  project_name = var.project_name
  environment  = var.environment
  tags         = local.common_tags

  # Encryption configuration
  enable_encryption = var.enable_monitoring_encryption
  kms_key_arn       = module.kms.kms_key_arn

  # Resource names for monitoring
  sqs_queue_name        = module.sqs.sqs_queue_name
  sqs_dlq_name          = module.sqs.sqs_dlq_name
  lambda_function_name  = var.create_lambda_resources ? module.lambda[0].lambda_function_name : ""
  eventbridge_rule_name = module.eventbridge.eventbridge_rule_name

  # Alarm configuration
  create_sqs_alarms         = var.create_sqs_alarms
  create_lambda_alarms      = var.create_lambda_alarms
  create_eventbridge_alarms = var.create_eventbridge_alarms
  create_dashboard          = var.create_cloudwatch_dashboard

  # Thresholds
  sqs_queue_depth_threshold = var.sqs_alarm_queue_depth_threshold
  lambda_duration_threshold = var.lambda_alarm_duration_threshold
  lambda_error_threshold    = var.lambda_alarm_error_threshold

  # Notifications
  sns_topic_arn = var.sns_topic_arn
}
