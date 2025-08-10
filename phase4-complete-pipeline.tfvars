# FASE 4: Pipeline Completo con Glue y Monitoreo
project_name = "glue-event-processor"
environment  = "dev"

# Control de fases - Pipeline completo
create_lambda_resources            = true  # ✅ Mantener Lambda
create_lambda_event_source_mapping = true  # ✅ Mantener conexión
create_glue_resources              = true  # ✅ ACTIVAR Glue para testing
create_monitoring_resources        = false # ❌ No ACTIVAR monitoreo
create_sample_partitions           = false # ❌ NO crear particiones automáticas

# Configuración Lambda
lambda_source_path = "./lambda/handler.py"
lambda_timeout     = 30
lambda_memory_size = 256
lambda_log_level   = "INFO"
lambda_batch_size  = 10

# Configuración Glue
glue_database_name  = "test_event_database"
glue_table_name     = "test_event_table"
glue_database_names = ["test_event_database"]
glue_table_names    = ["test_event_table"]

tags = {
  Environment = "dev"
  Project     = "glue-event-processor"
  ManagedBy   = "terraform"
  Phase       = "4-with-event-source"
}
