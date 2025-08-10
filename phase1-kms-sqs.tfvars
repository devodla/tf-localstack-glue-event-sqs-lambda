# FASE 1: Solo KMS y SQS
project_name = "glue-event-processor"
environment  = "dev"
aws_region   = "us-east-1"

# Control de fases
create_glue_resources              = false
create_lambda_resources            = false
create_lambda_event_source_mapping = false
create_monitoring_resources        = false

# Configuración SQS
sqs_max_receive_count                = 3
dlq_message_retention_seconds        = 1209600
main_queue_message_retention_seconds = 345600
sqs_receive_wait_time_seconds        = 20
sqs_visibility_timeout_seconds       = 180
kms_data_key_reuse_period_seconds    = 300

# Variables requeridas por los módulos (aunque no se usen en esta fase)
lambda_source_path  = "./lambda/handler.py"
lambda_timeout      = 30
glue_database_name  = "test_event_database"
glue_table_name     = "test_event_table"
glue_database_names = ["test_event_database"]
glue_table_names    = ["test_event_table"]

tags = {
  Environment = "dev"
  Project     = "glue-event-processor"
  ManagedBy   = "terraform"
  Phase       = "1-kms-sqs"
}
