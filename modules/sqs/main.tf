# ==============================================================================
# SQS MODULE - QUEUE MANAGEMENT
# ==============================================================================

# SQS Dead Letter Queue
resource "aws_sqs_queue" "dlq" {
  name                              = "${var.project_name}-glue-events-dlq"
  message_retention_seconds         = var.dlq_message_retention_seconds
  receive_wait_time_seconds         = var.sqs_receive_wait_time_seconds
  visibility_timeout_seconds        = var.sqs_visibility_timeout_seconds
  kms_master_key_id                 = var.kms_key_arn
  kms_data_key_reuse_period_seconds = var.kms_data_key_reuse_period_seconds

  tags = merge(var.tags, {
    Name        = "${var.project_name}-glue-events-dlq"
    Type        = "DeadLetterQueue"
    Module      = "sqs"
    CreatedDate = formatdate("YYYY-MM-DD", timestamp())
  })

  lifecycle {
    ignore_changes = [
      tags["CreatedDate"],  # Ignore CreatedDate changes after initial creation
      tags_all["CreatedDate"]
    ]
  }
}

# SQS Main Queue
resource "aws_sqs_queue" "main_queue" {
  name                              = "${var.project_name}-glue-events-queue"
  message_retention_seconds         = var.main_queue_message_retention_seconds
  receive_wait_time_seconds         = var.sqs_receive_wait_time_seconds
  visibility_timeout_seconds        = var.lambda_timeout * 6 # 6x lambda timeout as recommended
  kms_master_key_id                 = var.kms_key_arn
  kms_data_key_reuse_period_seconds = var.kms_data_key_reuse_period_seconds

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.dlq.arn
    maxReceiveCount     = var.max_receive_count
  })

  tags = merge(var.tags, {
    Name        = "${var.project_name}-glue-events-queue"
    Type        = "MainQueue"
    Module      = "sqs"
    CreatedDate = formatdate("YYYY-MM-DD", timestamp())
  })

  lifecycle {
    ignore_changes = [
      tags["CreatedDate"],  # Ignore CreatedDate changes after initial creation
      tags_all["CreatedDate"]
    ]
  }
}

# SQS Queue Policy for EventBridge
resource "aws_sqs_queue_policy" "main_queue_policy" {
  queue_url = aws_sqs_queue.main_queue.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowEventBridgeToSendMessages"
        Effect = "Allow"
        Principal = {
          Service = "events.amazonaws.com"
        }
        Action = [
          "sqs:SendMessage"
        ]
        Resource = aws_sqs_queue.main_queue.arn
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = var.account_id
          }
        }
      }
    ]
  })
}
