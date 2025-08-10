# ==============================================================================
# GLUE MODULE OUTPUTS
# ==============================================================================

output "glue_database_name" {
  description = "Name of the Glue database"
  value       = aws_glue_catalog_database.example_database.name
}

output "glue_database_arn" {
  description = "ARN of the Glue database"
  value       = aws_glue_catalog_database.example_database.arn
}

output "glue_table_name" {
  description = "Name of the Glue table"
  value       = aws_glue_catalog_table.example_table.name
}

output "glue_table_arn" {
  description = "ARN of the Glue table"
  value       = aws_glue_catalog_table.example_table.arn
}

output "s3_data_bucket_name" {
  description = "Name of the S3 bucket storing Glue table data"
  value       = aws_s3_bucket.glue_data_bucket.bucket
}

output "s3_data_bucket_arn" {
  description = "ARN of the S3 bucket storing Glue table data"
  value       = aws_s3_bucket.glue_data_bucket.arn
}

output "sample_partition_paths" {
  description = "List of sample partition paths created"
  value       = var.create_sample_partitions ? [for partition in aws_glue_partition.example_partitions : partition.storage_descriptor[0].location] : []
}

output "partition_columns" {
  description = "Partition columns of the Glue table"
  value = [
    {
      name = "year"
      type = "string"
    },
    {
      name = "month"
      type = "string"
    }
  ]
}
