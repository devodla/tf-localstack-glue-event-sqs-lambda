# ==============================================================================
# GLUE MODULE VARIABLES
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

variable "glue_database_name" {
  description = "Name of the Glue database (leave empty to use project_name-database)"
  type        = string
  default     = ""
}

variable "glue_table_name" {
  description = "Name of the Glue table"
  type        = string
  default     = "sales_data"
}

variable "create_sample_partitions" {
  description = "Whether to create sample partitions for testing"
  type        = bool
  default     = true
}
