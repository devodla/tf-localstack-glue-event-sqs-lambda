# FASE 3: Conectar Lambda con SQS (Event Source Mapping)
project_name = "glue-event-processor"
environment  = "dev"

# Control de fases - Activar conexión SQS → Lambda
create_lambda_resources            = true  # ✅ Mantener Lambda
create_lambda_event_source_mapping = true  # ✅ ACTIVAR conexión SQS → Lambda
create_glue_resources              = false # ❌ Mantener deshabilitado  
create_monitoring_resources        = false # ❌ Mantener deshabilitado

# Configuración Lambda
lambda_source_path = "./lambda/handler.py"
lambda_timeout = 30
lambda_memory_size = 256
lambda_log_level = "INFO"
lambda_batch_size = 10
lambda_maximum_batching_window_seconds = 5
lambda_parallelization_factor = 1

# Configuración SQS
sqs_max_receive_count                    = 3
dlq_message_retention_seconds            = 1209600
main_queue_message_retention_seconds     = 345600
sqs_receive_wait_time_seconds            = 20
sqs_visibility_timeout_seconds           = 180
kms_data_key_reuse_period_seconds        = 300

# Variables requeridas por los módulos
glue_database_name  = "test_event_database"
glue_table_name     = "test_event_table" 
glue_database_names = ["test_event_database"]
glue_table_names    = ["test_event_table"]

tags = {
  Environment = "dev"
  Project     = "glue-event-processor"
  ManagedBy   = "terraform"
  Phase       = "3-lambda-event-source"
}
