# ==============================================================================
# EVENTBRIDGE MODULE - EVENT RULE AND TARGETS
# ==============================================================================

# EventBridge Rule for Glue partition events
resource "aws_cloudwatch_event_rule" "glue_partition_events" {
  name        = "${var.project_name}-glue-partition-events"
  description = "Capture AWS Glue partition creation and alteration events"

  event_pattern = jsonencode({
    source      = ["aws.glue"]
    detail-type = ["Glue Data Catalog Table State Change"]
    detail = {
      databaseName = length(var.glue_database_names) > 0 ? var.glue_database_names : null
      tableName    = length(var.glue_table_names) > 0 ? var.glue_table_names : null
      typeOfChange = ["PartitionCreated", "PartitionModified"]
    }
  })

  tags = merge(var.tags, {
    Name        = "${var.project_name}-glue-partition-events"
    Module      = "eventbridge"
    CreatedDate = formatdate("YYYY-MM-DD", timestamp())
  })

  lifecycle {
    ignore_changes = [
      tags["CreatedDate"],
      tags_all["CreatedDate"]
    ]
  }
}

# EventBridge target - SQS
resource "aws_cloudwatch_event_target" "sqs_target" {
  rule      = aws_cloudwatch_event_rule.glue_partition_events.name
  target_id = "SendToSQS"
  arn       = var.sqs_queue_arn

  # Input transformer to send only relevant information
  input_transformer {
    input_paths = {
      account         = "$.account"
      region          = "$.region" 
      time           = "$.time"
      source         = "$.source"
      detail-type    = "$.detail-type"
      database       = "$.detail.databaseName"
      table          = "$.detail.tableName"
      change-type    = "$.detail.typeOfChange"
      partition      = "$.detail.partitionColumns"
      changed-parts  = "$.detail.changedPartitions"
    }

    input_template = jsonencode({
      eventInfo = {
        account    = "<account>"
        region     = "<region>"
        timestamp  = "<time>"
        source     = "<source>"
        detailType = "<detail-type>"
      }
      glueInfo = {
        database     = "<database>"
        table        = "<table>"
        changeType   = "<change-type>"
        partition    = "<partition>"
        changedParts = "<changed-parts>"
      }
      processedAt = "$${timestamp()}"
      eventId     = "$${aws.events.event.event-id}"
    })
  }
}
