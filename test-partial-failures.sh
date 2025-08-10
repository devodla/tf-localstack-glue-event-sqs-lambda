#!/bin/bash

# ==============================================================================
# Partial Batch Failure Testing Script
# ==============================================================================
# Script específico para testear el comportamiento de fallos parciales
# ==============================================================================

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Configuration
LOCALSTACK_ENDPOINT="http://localhost:4566"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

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

# Get Terraform outputs
get_terraform_outputs() {
    if [ ! -f "terraform.tfstate" ]; then
        print_error "No Terraform state found. Please run 'terraform apply' first."
        exit 1
    fi
    
    MAIN_QUEUE_URL=$(terraform output -raw main_queue_url 2>/dev/null || echo "")
    LAMBDA_FUNCTION_NAME=$(terraform output -raw lambda_function_name 2>/dev/null || echo "")
    
    if [ -z "$MAIN_QUEUE_URL" ]; then
        print_error "Could not get Terraform outputs."
        exit 1
    fi
}

# Function to send mixed batch with good and bad messages
send_mixed_batch() {
    print_info "Sending mixed batch with valid and invalid messages..."
    
    # Valid message 1
    local valid_message_1='{
        "eventInfo": {
            "account": "123456789012",
            "region": "us-east-1",
            "timestamp": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'",
            "source": "aws.glue",
            "detailType": "Glue Data Catalog Table State Change"
        },
        "glueInfo": {
            "database": "test-database",
            "table": "valid-table-1",
            "changeType": "PartitionCreated",
            "partition": [{"name": "year", "value": "2025"}]
        },
        "processedAt": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'"
    }'
    
    # Valid message 2
    local valid_message_2='{
        "eventInfo": {
            "account": "123456789012",
            "region": "us-east-1",
            "timestamp": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'",
            "source": "aws.glue",
            "detailType": "Glue Data Catalog Table State Change"
        },
        "glueInfo": {
            "database": "test-database",
            "table": "valid-table-2",
            "changeType": "PartitionModified",
            "partition": [{"name": "month", "value": "08"}]
        },
        "processedAt": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'"
    }'
    
    # Invalid JSON message (should not retry)
    local invalid_json_message='{"invalid": "json",'
    
    # Message with missing required fields (should not retry)
    local invalid_data_message='{
        "eventInfo": {
            "account": "123456789012"
        },
        "glueInfo": {}
    }'
    
    # Message with different database (should be skipped)
    local filtered_message='{
        "eventInfo": {
            "account": "123456789012",
            "region": "us-east-1",
            "timestamp": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'",
            "source": "aws.glue",
            "detailType": "Glue Data Catalog Table State Change"
        },
        "glueInfo": {
            "database": "different-database",
            "table": "filtered-table",
            "changeType": "PartitionCreated",
            "partition": [{"name": "year", "value": "2025"}]
        },
        "processedAt": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'"
    }'
    
    print_info "Sending 5 messages: 2 valid, 2 invalid (non-retryable), 1 filtered..."
    
    # Send all messages
    aws --endpoint-url="$LOCALSTACK_ENDPOINT" sqs send-message \
        --queue-url "$MAIN_QUEUE_URL" \
        --message-body "$valid_message_1" > /dev/null
        
    aws --endpoint-url="$LOCALSTACK_ENDPOINT" sqs send-message \
        --queue-url "$MAIN_QUEUE_URL" \
        --message-body "$valid_message_2" > /dev/null
        
    aws --endpoint-url="$LOCALSTACK_ENDPOINT" sqs send-message \
        --queue-url "$MAIN_QUEUE_URL" \
        --message-body "$invalid_json_message" > /dev/null
        
    aws --endpoint-url="$LOCALSTACK_ENDPOINT" sqs send-message \
        --queue-url "$MAIN_QUEUE_URL" \
        --message-body "$invalid_data_message" > /dev/null
        
    aws --endpoint-url="$LOCALSTACK_ENDPOINT" sqs send-message \
        --queue-url "$MAIN_QUEUE_URL" \
        --message-body "$filtered_message" > /dev/null
    
    print_success "Sent mixed batch of 5 messages"
}

# Function to send message that simulates retryable error
send_retryable_error_simulation() {
    print_info "Simulating retryable error scenario..."
    
    # We'll create a message and then manually set retry count
    local message='{
        "eventInfo": {
            "account": "123456789012",
            "region": "us-east-1",
            "timestamp": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'",
            "source": "aws.glue",
            "detailType": "Glue Data Catalog Table State Change"
        },
        "glueInfo": {
            "database": "test-database",
            "table": "retry-test-table",
            "changeType": "PartitionCreated",
            "partition": [{"name": "year", "value": "2025"}]
        },
        "processedAt": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'"
    }'
    
    aws --endpoint-url="$LOCALSTACK_ENDPOINT" sqs send-message \
        --queue-url "$MAIN_QUEUE_URL" \
        --message-body "$message" > /dev/null
        
    print_success "Sent message that will be processed normally (simulating retry behavior)"
}

# Function to check queue metrics
check_queue_metrics() {
    print_info "Checking SQS queue metrics..."
    
    local attrs=$(aws --endpoint-url="$LOCALSTACK_ENDPOINT" sqs get-queue-attributes \
        --queue-url "$MAIN_QUEUE_URL" \
        --attribute-names All \
        --output json 2>/dev/null)
    
    if [ $? -eq 0 ]; then
        local visible=$(echo "$attrs" | jq -r '.Attributes.ApproximateNumberOfMessages // "0"')
        local in_flight=$(echo "$attrs" | jq -r '.Attributes.ApproximateNumberOfMessagesNotVisible // "0"')
        
        print_success "Queue metrics - Visible: $visible, In Flight: $in_flight"
        
        if [ "$visible" -gt 0 ]; then
            print_warning "There are $visible messages still in the queue"
        fi
    else
        print_warning "Could not get queue metrics"
    fi
}

# Function to test direct Lambda invocation with mixed batch
test_lambda_mixed_batch() {
    print_info "Testing Lambda function with mixed batch directly..."
    
    local test_payload='{
        "Records": [
            {
                "messageId": "valid-msg-1",
                "receiptHandle": "receipt-1",
                "attributes": {"ApproximateReceiveCount": "1"},
                "body": "{\"eventInfo\":{\"account\":\"123456789012\",\"region\":\"us-east-1\",\"timestamp\":\"'$(date -u +%Y-%m-%dT%H:%M:%SZ)'\",\"source\":\"aws.glue\",\"detailType\":\"Glue Data Catalog Table State Change\"},\"glueInfo\":{\"database\":\"test-database\",\"table\":\"valid-table-1\",\"changeType\":\"PartitionCreated\",\"partition\":[{\"name\":\"year\",\"value\":\"2025\"}]},\"processedAt\":\"'$(date -u +%Y-%m-%dT%H:%M:%SZ)'\"}"
            },
            {
                "messageId": "valid-msg-2",
                "receiptHandle": "receipt-2", 
                "attributes": {"ApproximateReceiveCount": "1"},
                "body": "{\"eventInfo\":{\"account\":\"123456789012\",\"region\":\"us-east-1\",\"timestamp\":\"'$(date -u +%Y-%m-%dT%H:%M:%SZ)'\",\"source\":\"aws.glue\",\"detailType\":\"Glue Data Catalog Table State Change\"},\"glueInfo\":{\"database\":\"test-database\",\"table\":\"valid-table-2\",\"changeType\":\"PartitionModified\",\"partition\":[{\"name\":\"month\",\"value\":\"08\"}]},\"processedAt\":\"'$(date -u +%Y-%m-%dT%H:%M:%SZ)'\"}"
            },
            {
                "messageId": "invalid-json-msg",
                "receiptHandle": "receipt-3",
                "attributes": {"ApproximateReceiveCount": "1"},
                "body": "{\"invalid\": \"json\","
            },
            {
                "messageId": "missing-fields-msg", 
                "receiptHandle": "receipt-4",
                "attributes": {"ApproximateReceiveCount": "1"},
                "body": "{\"eventInfo\":{\"account\":\"123456789012\"},\"glueInfo\":{}}"
            },
            {
                "messageId": "retry-msg",
                "receiptHandle": "receipt-5",
                "attributes": {"ApproximateReceiveCount": "3"},
                "body": "{\"eventInfo\":{\"account\":\"123456789012\",\"region\":\"us-east-1\",\"timestamp\":\"'$(date -u +%Y-%m-%dT%H:%M:%SZ)'\",\"source\":\"aws.glue\",\"detailType\":\"Glue Data Catalog Table State Change\"},\"glueInfo\":{\"database\":\"test-database\",\"table\":\"retry-table\",\"changeType\":\"PartitionCreated\",\"partition\":[{\"name\":\"year\",\"value\":\"2025\"}]},\"processedAt\":\"'$(date -u +%Y-%m-%dT%H:%M:%SZ)'\"}"
            }
        ]
    }'
    
    local result=$(aws --endpoint-url="$LOCALSTACK_ENDPOINT" lambda invoke \
        --function-name "$LAMBDA_FUNCTION_NAME" \
        --payload "$test_payload" \
        response.json \
        --output json 2>/dev/null)
    
    if [ $? -eq 0 ] && [ -f "response.json" ]; then
        print_success "Lambda invoked successfully"
        echo -e "\n${YELLOW}Lambda Response Analysis:${NC}"
        
        local status_code=$(cat response.json | jq -r '.statusCode // 200')
        local summary=$(cat response.json | jq -r '.body.summary // {}')
        local batch_failures=$(cat response.json | jq '.batchItemFailures // []')
        
        echo "Status Code: $status_code"
        echo "Summary: $(echo "$summary" | jq '.')"
        echo -e "\n${YELLOW}Batch Item Failures (messages to retry):${NC}"
        echo "$batch_failures" | jq '.'
        
        local failure_count=$(echo "$batch_failures" | jq 'length')
        print_info "Expected: 0 items to retry (all errors are non-retryable)"
        print_info "Actual: $failure_count items to retry"
        
        if [ "$failure_count" -eq 0 ]; then
            print_success "✅ Partial batch failure working correctly - no retryable errors"
        else
            print_warning "⚠️  Unexpected retry items found"
        fi
        
        echo -e "\n${YELLOW}Full Response:${NC}"
        cat response.json | jq '.' 2>/dev/null || cat response.json
        rm -f response.json
    else
        print_error "Failed to invoke Lambda function"
        return 1
    fi
}

# Function to show expected behavior summary
show_expected_behavior() {
    print_info "Expected Partial Batch Failure Behavior Summary:"
    echo ""
    echo -e "${GREEN}✅ Should Process Successfully:${NC}"
    echo "  - Valid Glue partition events"
    echo "  - Events matching configured database filter"
    echo ""
    echo -e "${YELLOW}⚠️  Should Skip (No Retry):${NC}"
    echo "  - Events from different databases (filtered)"
    echo "  - Invalid JSON messages"
    echo "  - Messages missing required fields"
    echo ""
    echo -e "${RED}🔄 Should Retry:${NC}"
    echo "  - Connection errors"
    echo "  - Temporary service errors"
    echo "  - Unexpected system errors"
    echo ""
    echo -e "${BLUE}📊 Expected Results for Test Batch:${NC}"
    echo "  - 2 successful processing"
    echo "  - 2 non-retryable errors (discarded)"
    echo "  - 1 filtered/skipped"
    echo "  - 0 items marked for retry"
}

# Function to run comprehensive test
run_comprehensive_test() {
    print_info "Running comprehensive partial batch failure test..."
    echo -e "${BLUE}================================================================${NC}"
    
    show_expected_behavior
    
    echo -e "\n${YELLOW}Test 1: Direct Lambda Invocation with Mixed Batch${NC}"
    test_lambda_mixed_batch
    
    echo -e "\n${YELLOW}Test 2: SQS Mixed Batch Processing${NC}"
    send_mixed_batch
    sleep 5
    check_queue_metrics
    
    echo -e "\n${YELLOW}Test 3: Retryable Error Simulation${NC}"
    send_retryable_error_simulation
    sleep 3
    check_queue_metrics
    
    echo -e "\n${BLUE}================================================================${NC}"
    print_success "Comprehensive partial batch failure test completed!"
}

# Main script logic
main() {
    local command=${1:-help}
    
    case $command in
        "test-mixed-batch")
            get_terraform_outputs
            test_lambda_mixed_batch
            ;;
        "send-mixed")
            get_terraform_outputs
            send_mixed_batch
            ;;
        "send-retryable")
            get_terraform_outputs
            send_retryable_error_simulation
            ;;
        "check-metrics")
            get_terraform_outputs
            check_queue_metrics
            ;;
        "show-behavior")
            show_expected_behavior
            ;;
        "full-test")
            get_terraform_outputs
            run_comprehensive_test
            ;;
        "help"|*)
            echo -e "${BLUE}Partial Batch Failure Testing Script${NC}"
            echo ""
            echo "Usage: $0 [COMMAND]"
            echo ""
            echo "Commands:"
            echo "  test-mixed-batch    Test Lambda directly with mixed valid/invalid messages"
            echo "  send-mixed          Send mixed batch to SQS queue"
            echo "  send-retryable      Send message to simulate retryable error"
            echo "  check-metrics       Check SQS queue metrics"
            echo "  show-behavior       Show expected behavior summary"
            echo "  full-test          Run comprehensive test suite"
            echo "  help               Show this help message"
            echo ""
            ;;
    esac
}

main "$@"
