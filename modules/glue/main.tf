# ==============================================================================
# GLUE MODULE - DATABASE, TABLE, AND PARTITIONS
# ==============================================================================

# Random suffix for unique bucket naming
resource "random_string" "bucket_suffix" {
  length  = 8
  special = false
  upper   = false
}

# S3 Bucket for Glue table data
resource "aws_s3_bucket" "glue_data_bucket" {
  bucket        = "${var.project_name}-glue-data-${random_string.bucket_suffix.result}"
  force_destroy = true  # Permite eliminar bucket con contenido

  tags = merge(var.tags, {
    Name        = "${var.project_name}-glue-data-bucket"
    Purpose     = "GlueTableStorage"
    Environment = var.environment
    Module      = "glue"
  })
}

resource "aws_s3_bucket_versioning" "glue_data_bucket_versioning" {
  bucket = aws_s3_bucket.glue_data_bucket.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "glue_data_bucket_encryption" {
  bucket = aws_s3_bucket.glue_data_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Public access block (for security)
resource "aws_s3_bucket_public_access_block" "glue_data_bucket_pab" {
  bucket = aws_s3_bucket.glue_data_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Lifecycle configuration to delete objects automatically during destroy
resource "aws_s3_bucket_lifecycle_configuration" "glue_data_bucket_lifecycle" {
  bucket = aws_s3_bucket.glue_data_bucket.id

  rule {
    id     = "delete_all"
    status = "Enabled"

    expiration {
      days = 1  # Delete objects after 1 day (for testing/cleanup)
    }

    noncurrent_version_expiration {
      noncurrent_days = 1  # Delete non-current versions after 1 day
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 1  # Clean up incomplete uploads
    }
  }
}

# Create sample folders for partitions
resource "aws_s3_object" "sample_partition_folders" {
  for_each = toset([
    "sales-data/year=2024/month=01/",
    "sales-data/year=2024/month=02/",
    "sales-data/year=2025/month=01/",
    "sales-data/year=2025/month=08/"
  ])

  bucket = aws_s3_bucket.glue_data_bucket.id
  key    = each.value
  source = "/dev/null"

  tags = merge(var.tags, {
    Name   = "sample-partition-folder"
    Module = "glue"
  })
}

# Glue Database
resource "aws_glue_catalog_database" "example_database" {
  name        = var.glue_database_name != "" ? var.glue_database_name : "${var.project_name}-database"
  description = "Example Glue database for testing partition events"

  tags = merge(var.tags, {
    Name        = var.glue_database_name != "" ? var.glue_database_name : "${var.project_name}-database"
    Purpose     = "PartitionEventTesting"
    Environment = var.environment
    Module      = "glue"
  })
}

# Glue Table with partition columns
resource "aws_glue_catalog_table" "example_table" {
  name          = var.glue_table_name
  database_name = aws_glue_catalog_database.example_database.name
  description   = "Example partitioned table for testing Glue partition events"

  table_type = "EXTERNAL_TABLE"

  parameters = {
    "classification"         = "parquet"
    "compressionType"        = "gzip"
    "typeOfData"             = "file"
    "useGlueParquetWriter"   = "true"
    "projection.enabled"     = "false"
    "has_encrypted_data"     = "false"
    "skip.header.line.count" = "1"
  }

  storage_descriptor {
    location      = "s3://${aws_s3_bucket.glue_data_bucket.bucket}/sales-data/"
    input_format  = "org.apache.hadoop.hive.ql.io.parquet.MapredParquetInputFormat"
    output_format = "org.apache.hadoop.hive.ql.io.parquet.MapredParquetOutputFormat"

    ser_de_info {
      serialization_library = "org.apache.hadoop.hive.ql.io.parquet.serde.ParquetHiveSerDe"
      parameters = {
        "serialization.format" = "1"
      }
    }

    columns {
      name    = "transaction_id"
      type    = "bigint"
      comment = "Unique transaction identifier"
    }

    columns {
      name    = "customer_id"
      type    = "string"
      comment = "Customer identifier"
    }

    columns {
      name    = "product_name"
      type    = "string"
      comment = "Product name"
    }

    columns {
      name    = "amount"
      type    = "decimal(10,2)"
      comment = "Transaction amount"
    }

    columns {
      name    = "transaction_date"
      type    = "date"
      comment = "Date of transaction"
    }

    columns {
      name    = "region"
      type    = "string"
      comment = "Sales region"
    }
  }

  # Partition columns - these will trigger events when partitions are added/modified
  partition_keys {
    name    = "year"
    type    = "string"
    comment = "Year partition (YYYY)"
  }

  partition_keys {
    name    = "month"
    type    = "string"
    comment = "Month partition (MM)"
  }
}

# Sample partitions to demonstrate the functionality
resource "aws_glue_partition" "example_partitions" {
  for_each = var.create_sample_partitions ? toset([
    "year=2024/month=01",
    "year=2024/month=02",
    "year=2025/month=01"
  ]) : toset([])

  database_name = aws_glue_catalog_database.example_database.name
  table_name    = aws_glue_catalog_table.example_table.name

  partition_values = split("/", each.value)

  storage_descriptor {
    location      = "s3://${aws_s3_bucket.glue_data_bucket.bucket}/sales-data/${each.value}/"
    input_format  = "org.apache.hadoop.hive.ql.io.parquet.MapredParquetInputFormat"
    output_format = "org.apache.hadoop.hive.ql.io.parquet.MapredParquetOutputFormat"

    ser_de_info {
      serialization_library = "org.apache.hadoop.hive.ql.io.parquet.serde.ParquetHiveSerDe"
      parameters = {
        "serialization.format" = "1"
      }
    }

    columns {
      name = "transaction_id"
      type = "bigint"
    }
    columns {
      name = "customer_id"
      type = "string"
    }
    columns {
      name = "product_name"
      type = "string"
    }
    columns {
      name = "amount"
      type = "decimal(10,2)"
    }
    columns {
      name = "transaction_date"
      type = "date"
    }
    columns {
      name = "region"
      type = "string"
    }
  }
}
