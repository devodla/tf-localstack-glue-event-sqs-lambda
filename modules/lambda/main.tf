# ==============================================================================
# LAMBDA MODULE - FUNCTION AND EVENT SOURCE MAPPING
# ==============================================================================

# IAM Role for Lambda
resource "aws_iam_role" "lambda_role" {
  name = "${var.project_name}-glue-events-lambda-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })

  tags = merge(var.tags, {
    Name   = "${var.project_name}-glue-events-lambda-role"
    Module = "lambda"
  })
}

# Lambda basic execution role
resource "aws_iam_role_policy_attachment" "lambda_basic_execution" {
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
  role       = aws_iam_role.lambda_role.name
}

# Custom policy for SQS access
resource "aws_iam_role_policy" "lambda_sqs_policy" {
  name = "${var.project_name}-lambda-sqs-policy"
  role = aws_iam_role.lambda_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "sqs:ReceiveMessage",
          "sqs:DeleteMessage",
          "sqs:GetQueueAttributes"
        ]
        Resource = var.sqs_queue_arn
      },
      {
        Effect = "Allow"
        Action = [
          "kms:Decrypt",
          "kms:DescribeKey"
        ]
        Resource = var.kms_key_arn
      }
    ]
  })
}

# Zip the lambda function
data "archive_file" "lambda_zip" {
  type        = "zip"
  source_file = var.lambda_source_path
  output_path = "${path.root}/lambda-deployment.zip"
}

# Lambda Function
resource "aws_lambda_function" "glue_event_processor" {
  filename         = data.archive_file.lambda_zip.output_path
  function_name    = "${var.project_name}-glue-event-processor"
  role             = aws_iam_role.lambda_role.arn
  handler          = "handler.lambda_handler"
  runtime          = "python3.11"
  timeout          = var.lambda_timeout
  memory_size      = var.lambda_memory_size
  source_code_hash = data.archive_file.lambda_zip.output_base64sha256

  environment {
    variables = {
      LOG_LEVEL     = var.lambda_log_level
      PROJECT_NAME  = var.project_name
      GLUE_DATABASE = var.glue_database_name
      SQS_QUEUE_URL = var.sqs_queue_url
    }
  }

  tags = merge(var.tags, {
    Name   = "${var.project_name}-glue-event-processor"
    Module = "lambda"
  })

  depends_on = [
    aws_iam_role_policy_attachment.lambda_basic_execution,
    aws_iam_role_policy.lambda_sqs_policy
  ]
}

# Lambda event source mapping for SQS - created separately to allow phased deployment
resource "aws_lambda_event_source_mapping" "sqs_lambda_trigger" {
  count = var.create_event_source_mapping ? 1 : 0

  event_source_arn = var.sqs_queue_arn
  function_name    = aws_lambda_function.glue_event_processor.arn
  batch_size       = var.lambda_batch_size
  enabled          = true

  # Batching configuration
  maximum_batching_window_in_seconds = var.lambda_maximum_batching_window_seconds

  # Partial batch failure handling - only failed records will be retried
  function_response_types = ["ReportBatchItemFailures"]

  # Advanced error handling configuration
  maximum_record_age_in_seconds = var.lambda_maximum_record_age_seconds
  parallelization_factor        = var.lambda_parallelization_factor

  depends_on = [
    aws_iam_role_policy.lambda_sqs_policy
  ]
}
