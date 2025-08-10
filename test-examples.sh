#!/bin/bash

# ==============================================================================
# AWS Glue Partition Event Processor - Testing Examples
# ==============================================================================
# Este script demuestra todos los métodos de testing documentados en el README
# ==============================================================================

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
MAGENTA='\033[0;35m'
NC='\033[0m'

# Configuration
LOCALSTACK_ENDPOINT="http://localhost:4566"
SQS_QUEUE_URL="http://sqs.us-east-1.localhost.localstack.cloud:4566/000000000000/glue-event-processor-glue-events-queue"
LAMBDA_FUNCTION_NAME="glue-event-processor-glue-event-processor"
LOG_GROUP_NAME="/aws/lambda/glue-event-processor-glue-event-processor"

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

print_header() {
    echo -e "${MAGENTA}[TEST]${NC} $1"
}

print_separator() {
    echo -e "${BLUE}================================================================${NC}"
}

# Method 1: EventBridge Simulation
test_eventbridge_simulation() {
    print_header "Method 1: EventBridge Simulation"
    
    # Create test event file
    cat > test-glue-event.json << EOF
[
  {
    "Source": "aws.glue",
    "DetailType": "Glue Data Catalog Table State Change", 
    "Detail": "{\"databaseName\": \"test_event_database\", \"tableName\": \"test_event_table\", \"partitionColumns\": [\"year=2025\", \"month=12\"], \"typeOfChange\": \"PartitionCreated\"}",
    "Resources": [],
    "Time": "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  }
]
EOF

    print_info "Created test-glue-event.json"
    print_info "Sending event to EventBridge..."
    
    local result=$(aws --endpoint-url="$LOCALSTACK_ENDPOINT" events put-events --entries file://test-glue-event.json)
    local event_id=$(echo "$result" | jq -r '.Entries[0].EventId')
    
    if [ "$event_id" != "null" ] && [ -n "$event_id" ]; then
        print_success "Event sent to EventBridge! Event ID: $event_id"
    else
        print_error "Failed to send event to EventBridge"
        return 1
    fi
    
    print_info "Waiting 5 seconds for processing..."
    sleep 5
    
    check_lambda_logs "EventBridge simulation"
}

# Method 2: Direct SQS Message
test_direct_sqs_message() {
    print_header "Method 2: Direct SQS Message"
    
    # Create properly formatted message
    cat > direct-sqs-message.json << EOF
{
  "eventId": "test-direct-event-$(date +%s)",
  "eventInfo": {
    "account": "000000000000",
    "detailType": "Glue Data Catalog Table State Change",
    "region": "us-east-1",
    "source": "aws.glue",
    "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  },
  "glueInfo": {
    "changeType": "PartitionCreated",
    "database": "test_event_database",
    "partition": ["year=2025", "month=12"],
    "table": "test_event_table"
  },
  "processedAt": "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
}
EOF

    print_info "Created direct-sqs-message.json"
    print_info "Sending message directly to SQS..."
    
    local result=$(aws --endpoint-url="$LOCALSTACK_ENDPOINT" sqs send-message \
        --queue-url "$SQS_QUEUE_URL" \
        --message-body "$(cat direct-sqs-message.json)")
    
    local message_id=$(echo "$result" | jq -r '.MessageId')
    
    if [ "$message_id" != "null" ] && [ -n "$message_id" ]; then
        print_success "Message sent to SQS! Message ID: $message_id"
    else
        print_error "Failed to send message to SQS"
        return 1
    fi
    
    print_info "Waiting 3 seconds for Lambda processing..."
    sleep 3
    
    check_lambda_logs "Direct SQS message"
}

# Method 3: Direct Lambda Invocation
test_direct_lambda_invocation() {
    print_header "Method 3: Direct Lambda Invocation"
    
    print_info "Invoking Lambda directly with test payload..."
    
    local result=$(echo '{"test": "direct lambda invoke", "timestamp": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'"}' | \
        aws --endpoint-url="$LOCALSTACK_ENDPOINT" lambda invoke \
        --function-name "$LAMBDA_FUNCTION_NAME" \
        --cli-binary-format raw-in-base64-out \
        --payload file:///dev/stdin response.json 2>&1)
    
    local status_code=$(echo "$result" | jq -r '.StatusCode' 2>/dev/null || echo "")
    
    if [ "$status_code" = "200" ]; then
        print_success "Lambda invoked successfully! Status Code: 200"
        print_info "Response: $(cat response.json)"
    else
        print_error "Failed to invoke Lambda"
        echo "$result"
        return 1
    fi
    
    check_lambda_logs "Direct Lambda invocation"
}

# Method 4: Using E2E Script
test_e2e_script() {
    print_header "Method 4: End-to-End Script"
    
    if [ ! -f "./test-e2e-glue.sh" ]; then
        print_error "test-e2e-glue.sh not found!"
        return 1
    fi
    
    print_info "Making test-e2e-glue.sh executable..."
    chmod +x ./test-e2e-glue.sh
    
    print_info "Running create-partition test..."
    ./test-e2e-glue.sh create-partition 2025 $(date +%m) || {
        print_warning "E2E partition creation may have failed (expected with LocalStack)"
    }
    
    print_info "Checking for events..."
    ./test-e2e-glue.sh check-events || {
        print_warning "No events found (expected with LocalStack Glue limitations)"
    }
    
    print_info "Listing Glue resources..."
    ./test-e2e-glue.sh list-resources || {
        print_warning "Could not list Glue resources"
    }
    
    print_success "E2E script tests completed"
}

# Function to check Lambda logs
check_lambda_logs() {
    local test_name="$1"
    
    print_info "Checking Lambda logs for: $test_name"
    
    # Get latest log stream
    local log_stream=$(aws --endpoint-url="$LOCALSTACK_ENDPOINT" logs describe-log-streams \
        --log-group-name "$LOG_GROUP_NAME" \
        --order-by LastEventTime --descending --max-items 1 \
        --query 'logStreams[0].logStreamName' --output text 2>/dev/null)
    
    if [ "$log_stream" != "None" ] && [ -n "$log_stream" ]; then
        print_success "Found log stream: $log_stream"
        
        # Get recent logs (last 2 minutes)
        local start_time=$(date -d '2 minutes ago' +%s)000
        local logs=$(aws --endpoint-url="$LOCALSTACK_ENDPOINT" logs get-log-events \
            --log-group-name "$LOG_GROUP_NAME" \
            --log-stream-name "$log_stream" \
            --start-time "$start_time" \
            --query 'events[?contains(message, `LAMBDA TRIGGERED`) || contains(message, `PROCESSING COMPLETE`) || contains(message, `changeType`)].[timestamp,message]' \
            --output text 2>/dev/null)
        
        if [ -n "$logs" ]; then
            print_success "Recent Lambda activity found:"
            echo "$logs" | head -10
        else
            print_warning "No recent Lambda activity found"
        fi
    else
        print_warning "No log streams found"
    fi
    
    echo ""
}

# Function to verify infrastructure
verify_infrastructure() {
    print_header "Verifying Infrastructure"
    
    # Check Lambda function
    local lambda_exists=$(aws --endpoint-url="$LOCALSTACK_ENDPOINT" lambda get-function \
        --function-name "$LAMBDA_FUNCTION_NAME" \
        --query 'Configuration.FunctionName' --output text 2>/dev/null)
    
    if [ "$lambda_exists" = "$LAMBDA_FUNCTION_NAME" ]; then
        print_success "✅ Lambda function exists"
    else
        print_error "❌ Lambda function not found!"
        return 1
    fi
    
    # Check SQS queue
    local queue_exists=$(aws --endpoint-url="$LOCALSTACK_ENDPOINT" sqs get-queue-attributes \
        --queue-url "$SQS_QUEUE_URL" \
        --query 'Attributes.QueueArn' --output text 2>/dev/null)
    
    if [ -n "$queue_exists" ] && [ "$queue_exists" != "null" ]; then
        print_success "✅ SQS queue exists"
    else
        print_error "❌ SQS queue not found!"
        return 1
    fi
    
    # Check EventBridge rule
    local rule_exists=$(aws --endpoint-url="$LOCALSTACK_ENDPOINT" events describe-rule \
        --name "glue-event-processor-glue-partition-events" \
        --query 'Name' --output text 2>/dev/null)
    
    if [ "$rule_exists" = "glue-event-processor-glue-partition-events" ]; then
        print_success "✅ EventBridge rule exists"
    else
        print_error "❌ EventBridge rule not found!"
        return 1
    fi
    
    print_success "Infrastructure verification complete!"
    echo ""
}

# Main function to run all tests
run_all_tests() {
    print_separator
    echo -e "${MAGENTA}AWS Glue Partition Event Processor - Testing Suite${NC}"
    print_separator
    
    verify_infrastructure || {
        print_error "Infrastructure verification failed. Please run terraform apply first."
        exit 1
    }
    
    # Run all test methods
    test_eventbridge_simulation
    print_separator
    
    test_direct_sqs_message  
    print_separator
    
    test_direct_lambda_invocation
    print_separator
    
    test_e2e_script
    print_separator
    
    print_success "🎉 All testing methods completed!"
    print_info "Check the logs above for detailed results."
    print_info ""
    print_info "Next steps:"
    print_info "1. Review Lambda logs for processing details"
    print_info "2. Test with your own Glue partition creation"
    print_info "3. Deploy to real AWS for production testing"
}

# Show usage
show_usage() {
    echo -e "${BLUE}AWS Glue Partition Event Processor - Testing Examples${NC}"
    echo ""
    echo "Usage: $0 [COMMAND]"
    echo ""
    echo "Commands:"
    echo "  all                    Run all test methods"
    echo "  eventbridge           Test EventBridge simulation"
    echo "  sqs                   Test direct SQS message"
    echo "  lambda                Test direct Lambda invocation"
    echo "  e2e                   Test using E2E script"
    echo "  verify                Verify infrastructure only"
    echo "  help                  Show this help message"
    echo ""
    echo "Examples:"
    echo "  $0 all                # Run complete test suite"
    echo "  $0 eventbridge        # Test EventBridge method only"
    echo "  $0 verify             # Check if infrastructure is deployed"
    echo ""
}

# Main script logic
main() {
    local command=${1:-help}
    
    case $command in
        "all")
            run_all_tests
            ;;
        "eventbridge")
            verify_infrastructure && test_eventbridge_simulation
            ;;
        "sqs")
            verify_infrastructure && test_direct_sqs_message
            ;;
        "lambda")
            verify_infrastructure && test_direct_lambda_invocation
            ;;
        "e2e")
            verify_infrastructure && test_e2e_script
            ;;
        "verify")
            verify_infrastructure
            ;;
        "help"|*)
            show_usage
            ;;
    esac
}

# Cleanup function
cleanup() {
    print_info "Cleaning up temporary files..."
    rm -f test-glue-event.json direct-sqs-message.json response.json partition.json
}

# Set trap for cleanup
trap cleanup EXIT

main "$@"
