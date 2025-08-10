#!/bin/bash

# ==============================================================================
# LocalStack Testing Script for Glue Partition Event Processor
# ==============================================================================
# Este script facilita las pruebas de la infraestructura en LocalStack
# ==============================================================================

set -e  # Exit on any error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
LOCALSTACK_ENDPOINT="http://localhost:4566"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Function to print colored output
print_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Function to check if LocalStack is running
check_localstack() {
    print_info "Checking LocalStack status..."
    if curl -s "$LOCALSTACK_ENDPOINT/health" > /dev/null 2>&1; then
        print_success "LocalStack is running"
    else
        print_error "LocalStack is not running. Please start LocalStack first."
        print_info "Start LocalStack with: localstack start"
        exit 1
    fi
}

# Function to check if Terraform is initialized
check_terraform() {
    print_info "Checking Terraform initialization..."
    if [ ! -d ".terraform" ]; then
        print_warning "Terraform not initialized. Running terraform init..."
        terraform init
    fi
    print_success "Terraform is ready"
}

# Function to get Terraform outputs
get_terraform_outputs() {
    print_info "Getting Terraform outputs..."
    
    # Check if terraform state exists
    if [ ! -f "terraform.tfstate" ]; then
        print_error "No Terraform state found. Please run 'terraform apply' first."
        exit 1
    fi
    
    MAIN_QUEUE_URL=$(terraform output -raw main_queue_url 2>/dev/null || echo "")
    DLQ_URL=$(terraform output -raw dlq_url 2>/dev/null || echo "")
    LAMBDA_FUNCTION_NAME=$(terraform output -raw lambda_function_name 2>/dev/null || echo "")
    EVENTBRIDGE_RULE_NAME=$(terraform output -raw eventbridge_rule_name 2>/dev/null || echo "")
    
    if [ -z "$MAIN_QUEUE_URL" ]; then
        print_error "Could not get Terraform outputs. Make sure infrastructure is deployed."
        exit 1
    fi
    
    print_success "Got Terraform outputs"
}

# Function to list all resources
list_resources() {
    print_info "Listing deployed resources..."
    
    echo -e "\n${YELLOW}SQS Queues:${NC}"
    aws --endpoint-url="$LOCALSTACK_ENDPOINT" sqs list-queues --query 'QueueUrls' --output table 2>/dev/null || print_warning "Could not list SQS queues"
    
    echo -e "\n${YELLOW}Lambda Functions:${NC}"
    aws --endpoint-url="$LOCALSTACK_ENDPOINT" lambda list-functions --query 'Functions[*].FunctionName' --output table 2>/dev/null || print_warning "Could not list Lambda functions"
    
    echo -e "\n${YELLOW}EventBridge Rules:${NC}"
    aws --endpoint-url="$LOCALSTACK_ENDPOINT" events list-rules --query 'Rules[*].[Name,State]' --output table 2>/dev/null || print_warning "Could not list EventBridge rules"
    
    echo -e "\n${YELLOW}KMS Keys:${NC}"
    aws --endpoint-url="$LOCALSTACK_ENDPOINT" kms list-keys --query 'Keys[*].KeyId' --output table 2>/dev/null || print_warning "Could not list KMS keys"
}

# Function to send test message directly to SQS
test_sqs_direct() {
    print_info "Sending test message directly to SQS queue..."
    
    local message_body='{
        "eventInfo": {
            "account": "123456789012",
            "region": "us-east-1",
            "timestamp": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'",
            "source": "aws.glue",
            "detailType": "Glue Data Catalog Table State Change"
        },
        "glueInfo": {
            "database": "test-database",
            "table": "test-table",
            "changeType": "PartitionCreated",
            "partition": [{"name": "year", "value": "2025"}, {"name": "month", "value": "08"}]
        },
        "processedAt": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'"
    }'
    
    local result=$(aws --endpoint-url="$LOCALSTACK_ENDPOINT" sqs send-message \
        --queue-url "$MAIN_QUEUE_URL" \
        --message-body "$message_body" \
        --output json 2>/dev/null)
    
    if [ $? -eq 0 ]; then
        local message_id=$(echo "$result" | grep -o '"MessageId":"[^"]*"' | cut -d'"' -f4)
        print_success "Message sent successfully with ID: $message_id"
    else
        print_error "Failed to send message to SQS"
        return 1
    fi
}

# Function to send test event via EventBridge
test_eventbridge() {
    print_info "Sending test event via EventBridge..."
    
    local event_detail='{
        "databaseName": "test-database",
        "tableName": "test-table",
        "typeOfChange": "PartitionCreated",
        "partitionColumns": [
            {"name": "year", "value": "2025"},
            {"name": "month", "value": "08"}
        ]
    }'
    
    local result=$(aws --endpoint-url="$LOCALSTACK_ENDPOINT" events put-events \
        --entries '[{
            "Source": "aws.glue",
            "DetailType": "Glue Data Catalog Table State Change",
            "Detail": "'"$(echo "$event_detail" | tr -d '\n' | sed 's/"/\\"/g')"'"
        }]' \
        --output json 2>/dev/null)
    
    if [ $? -eq 0 ]; then
        print_success "Event sent successfully via EventBridge"
    else
        print_error "Failed to send event via EventBridge"
        return 1
    fi
}

# Function to check SQS messages
check_sqs_messages() {
    print_info "Checking for messages in main queue..."
    
    local messages=$(aws --endpoint-url="$LOCALSTACK_ENDPOINT" sqs receive-message \
        --queue-url "$MAIN_QUEUE_URL" \
        --max-number-of-messages 10 \
        --wait-time-seconds 5 \
        --output json 2>/dev/null)
    
    if [ $? -eq 0 ] && [ "$messages" != "null" ] && [ "$messages" != "{}" ]; then
        local count=$(echo "$messages" | jq '.Messages | length' 2>/dev/null || echo "0")
        if [ "$count" -gt 0 ]; then
            print_success "Found $count messages in main queue"
            echo "$messages" | jq '.Messages[] | {MessageId, Body}' 2>/dev/null || echo "$messages"
        else
            print_info "No messages in main queue"
        fi
    else
        print_info "No messages in main queue"
    fi
    
    print_info "Checking for messages in DLQ..."
    local dlq_messages=$(aws --endpoint-url="$LOCALSTACK_ENDPOINT" sqs receive-message \
        --queue-url "$DLQ_URL" \
        --max-number-of-messages 10 \
        --wait-time-seconds 2 \
        --output json 2>/dev/null)
    
    if [ $? -eq 0 ] && [ "$dlq_messages" != "null" ] && [ "$dlq_messages" != "{}" ]; then
        local dlq_count=$(echo "$dlq_messages" | jq '.Messages | length' 2>/dev/null || echo "0")
        if [ "$dlq_count" -gt 0 ]; then
            print_warning "Found $dlq_count messages in DLQ - there might be processing errors"
            echo "$dlq_messages" | jq '.Messages[] | {MessageId, Body}' 2>/dev/null || echo "$dlq_messages"
        else
            print_success "No messages in DLQ"
        fi
    else
        print_success "No messages in DLQ"
    fi
}

# Function to invoke Lambda directly
test_lambda_direct() {
    print_info "Testing Lambda function directly..."
    
    local test_payload='{
        "Records": [{
            "messageId": "test-message-123",
            "receiptHandle": "test-receipt-handle",
            "body": "{\"eventInfo\":{\"account\":\"123456789012\",\"region\":\"us-east-1\",\"timestamp\":\"'$(date -u +%Y-%m-%dT%H:%M:%SZ)'\",\"source\":\"aws.glue\",\"detailType\":\"Glue Data Catalog Table State Change\"},\"glueInfo\":{\"database\":\"test-database\",\"table\":\"test-table\",\"changeType\":\"PartitionCreated\",\"partition\":[{\"name\":\"year\",\"value\":\"2025\"}]},\"processedAt\":\"'$(date -u +%Y-%m-%dT%H:%M:%SZ)'\"}"
        }]
    }'
    
    local result=$(aws --endpoint-url="$LOCALSTACK_ENDPOINT" lambda invoke \
        --function-name "$LAMBDA_FUNCTION_NAME" \
        --payload "$test_payload" \
        response.json \
        --output json 2>/dev/null)
    
    if [ $? -eq 0 ] && [ -f "response.json" ]; then
        print_success "Lambda invoked successfully"
        echo -e "\n${YELLOW}Lambda Response:${NC}"
        cat response.json | jq '.' 2>/dev/null || cat response.json
        rm -f response.json
    else
        print_error "Failed to invoke Lambda function"
        return 1
    fi
}

# Function to check Lambda logs (LocalStack specific)
check_lambda_logs() {
    print_info "Checking Lambda logs..."
    print_warning "Note: In LocalStack, Lambda logs typically go to the LocalStack container logs"
    print_info "To see Lambda logs, check the LocalStack container output or use:"
    print_info "docker logs \$(docker ps -q --filter ancestor=localstack/localstack) | grep lambda"
}

# Function to show resource metrics
show_metrics() {
    print_info "Showing resource metrics..."
    
    echo -e "\n${YELLOW}SQS Queue Attributes:${NC}"
    aws --endpoint-url="$LOCALSTACK_ENDPOINT" sqs get-queue-attributes \
        --queue-url "$MAIN_QUEUE_URL" \
        --attribute-names All \
        --output table 2>/dev/null || print_warning "Could not get queue attributes"
    
    echo -e "\n${YELLOW}Lambda Function Configuration:${NC}"
    aws --endpoint-url="$LOCALSTACK_ENDPOINT" lambda get-function-configuration \
        --function-name "$LAMBDA_FUNCTION_NAME" \
        --output table 2>/dev/null || print_warning "Could not get Lambda configuration"
}

# Function to run full test suite
run_full_test() {
    print_info "Running full test suite..."
    echo -e "${BLUE}==============================================================${NC}"
    
    # Test 1: Direct SQS message
    echo -e "\n${YELLOW}Test 1: Direct SQS Message${NC}"
    test_sqs_direct
    sleep 3  # Wait for processing
    check_sqs_messages
    
    # Test 2: EventBridge event
    echo -e "\n${YELLOW}Test 2: EventBridge Event${NC}"
    test_eventbridge
    sleep 5  # Wait for processing
    check_sqs_messages
    
    # Test 3: Direct Lambda invocation
    echo -e "\n${YELLOW}Test 3: Direct Lambda Invocation${NC}"
    test_lambda_direct
    
    # Test 4: Check logs
    echo -e "\n${YELLOW}Test 4: Lambda Logs${NC}"
    check_lambda_logs
    
    echo -e "\n${BLUE}==============================================================${NC}"
    print_success "Full test suite completed!"
}

# Function to clean up messages
cleanup_messages() {
    print_info "Cleaning up messages from queues..."
    
    # Purge main queue
    aws --endpoint-url="$LOCALSTACK_ENDPOINT" sqs purge-queue \
        --queue-url "$MAIN_QUEUE_URL" 2>/dev/null && \
        print_success "Main queue purged" || \
        print_warning "Could not purge main queue"
    
    # Purge DLQ
    aws --endpoint-url="$LOCALSTACK_ENDPOINT" sqs purge-queue \
        --queue-url "$DLQ_URL" 2>/dev/null && \
        print_success "DLQ purged" || \
        print_warning "Could not purge DLQ"
}

# Function to show usage
show_usage() {
    echo -e "${BLUE}Glue Partition Event Processor - LocalStack Testing Script${NC}"
    echo ""
    echo "Usage: $0 [COMMAND]"
    echo ""
    echo "Commands:"
    echo "  init                 Initialize and check prerequisites"
    echo "  list                 List deployed resources"
    echo "  test-sqs            Send test message directly to SQS"
    echo "  test-eventbridge    Send test event via EventBridge"  
    echo "  test-lambda         Test Lambda function directly"
    echo "  check-messages      Check for messages in SQS queues"
    echo "  check-logs          Check Lambda logs"
    echo "  show-metrics        Show resource metrics"
    echo "  full-test           Run complete test suite"
    echo "  cleanup             Clean up messages from queues"
    echo "  help                Show this help message"
    echo ""
    echo "Examples:"
    echo "  $0 init              # Initialize and check prerequisites"
    echo "  $0 full-test         # Run all tests"
    echo "  $0 test-sqs          # Test SQS messaging"
    echo ""
}

# Main script logic
main() {
    local command=${1:-help}
    
    case $command in
        "init")
            check_localstack
            check_terraform
            get_terraform_outputs
            print_success "Initialization complete"
            ;;
        "list")
            check_localstack
            get_terraform_outputs
            list_resources
            ;;
        "test-sqs")
            check_localstack
            get_terraform_outputs
            test_sqs_direct
            ;;
        "test-eventbridge")
            check_localstack
            get_terraform_outputs
            test_eventbridge
            ;;
        "test-lambda")
            check_localstack
            get_terraform_outputs
            test_lambda_direct
            ;;
        "check-messages")
            check_localstack
            get_terraform_outputs
            check_sqs_messages
            ;;
        "check-logs")
            get_terraform_outputs
            check_lambda_logs
            ;;
        "show-metrics")
            check_localstack
            get_terraform_outputs
            show_metrics
            ;;
        "full-test")
            check_localstack
            get_terraform_outputs
            run_full_test
            ;;
        "cleanup")
            check_localstack
            get_terraform_outputs
            cleanup_messages
            ;;
        "help"|*)
            show_usage
            ;;
    esac
}

# Run main function with all arguments
main "$@"
