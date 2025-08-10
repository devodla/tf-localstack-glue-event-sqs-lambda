#!/bin/bash

# ==============================================================================
# End-to-End Glue Partition Event Testing Script
# ==============================================================================
# Este script prueba el flujo completo de eventos de particiones de Glue
# desde la creación de particiones hasta el procesamiento en Lambda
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
    echo -e "${MAGENTA}[STEP]${NC} $1"
}

# Get Terraform outputs
get_terraform_outputs() {
    if [ ! -f "terraform.tfstate" ]; then
        print_error "No Terraform state found. Please run 'terraform apply' first."
        exit 1
    fi
    
    DATABASE_NAME=$(terraform output -raw glue_database_name 2>/dev/null || echo "")
    TABLE_NAME=$(terraform output -raw glue_table_name 2>/dev/null || echo "")
    S3_BUCKET=$(terraform output -raw s3_data_bucket_name 2>/dev/null || echo "")
    MAIN_QUEUE_URL=$(terraform output -raw main_queue_url 2>/dev/null || echo "")
    LAMBDA_FUNCTION_NAME=$(terraform output -raw lambda_function_name 2>/dev/null || echo "")
    
    if [ -z "$DATABASE_NAME" ] || [ -z "$TABLE_NAME" ]; then
        print_error "Could not get Terraform outputs for Glue resources."
        exit 1
    fi
    
    print_success "Retrieved Terraform outputs"
    echo "  Database: $DATABASE_NAME"
    echo "  Table: $TABLE_NAME"
    echo "  S3 Bucket: $S3_BUCKET"
}

# Function to list existing Glue resources
list_glue_resources() {
    print_header "Listing Existing Glue Resources"
    
    print_info "Glue Databases:"
    aws --endpoint-url="$LOCALSTACK_ENDPOINT" glue get-databases --query 'DatabaseList[*].Name' --output table 2>/dev/null || print_warning "Could not list databases"
    
    print_info "Tables in database '$DATABASE_NAME':"
    aws --endpoint-url="$LOCALSTACK_ENDPOINT" glue get-tables \
        --database-name "$DATABASE_NAME" \
        --query 'TableList[*].[Name,StorageDescriptor.Location]' \
        --output table 2>/dev/null || print_warning "Could not list tables"
    
    print_info "Existing partitions in table '$TABLE_NAME':"
    aws --endpoint-url="$LOCALSTACK_ENDPOINT" glue get-partitions \
        --database-name "$DATABASE_NAME" \
        --table-name "$TABLE_NAME" \
        --query 'Partitions[*].[Values,StorageDescriptor.Location]' \
        --output table 2>/dev/null || print_warning "Could not list partitions"
}

# Function to list S3 structure
list_s3_structure() {
    print_header "S3 Data Structure"
    
    print_info "S3 bucket contents:"
    aws --endpoint-url="$LOCALSTACK_ENDPOINT" s3 ls s3://$S3_BUCKET/sales-data/ --recursive 2>/dev/null || print_warning "Could not list S3 contents"
}

# Function to create a new partition and trigger event
create_new_partition() {
    local year=${1:-2025}
    local month=${2:-08}
    
    print_header "Creating New Partition: year=$year/month=$month"
    
    # Create S3 folder first
    print_info "Creating S3 folder for partition..."
    aws --endpoint-url="$LOCALSTACK_ENDPOINT" s3api put-object \
        --bucket "$S3_BUCKET" \
        --key "sales-data/year=$year/month=$month/" \
        --body /dev/null 2>/dev/null || print_warning "Could not create S3 folder"
    
    # Create the partition
    print_info "Creating Glue partition..."
    
    local partition_json='{
        "Values": ["'$year'", "'$month'"],
        "StorageDescriptor": {
            "Location": "s3://'$S3_BUCKET'/sales-data/year='$year'/month='$month'/",
            "InputFormat": "org.apache.hadoop.hive.ql.io.parquet.MapredParquetInputFormat",
            "OutputFormat": "org.apache.hadoop.hive.ql.io.parquet.MapredParquetOutputFormat",
            "SerdeInfo": {
                "SerializationLibrary": "org.apache.hadoop.hive.ql.io.parquet.serde.ParquetHiveSerDe",
                "Parameters": {
                    "serialization.format": "1"
                }
            },
            "Columns": [
                {"Name": "transaction_id", "Type": "bigint"},
                {"Name": "customer_id", "Type": "string"},
                {"Name": "product_name", "Type": "string"},
                {"Name": "amount", "Type": "decimal(10,2)"},
                {"Name": "transaction_date", "Type": "date"},
                {"Name": "region", "Type": "string"}
            ]
        }
    }'
    
    local result=$(aws --endpoint-url="$LOCALSTACK_ENDPOINT" glue create-partition \
        --database-name "$DATABASE_NAME" \
        --table-name "$TABLE_NAME" \
        --partition-input "$partition_json" \
        --output json 2>&1)
    
    if [ $? -eq 0 ]; then
        print_success "Partition year=$year/month=$month created successfully"
        echo "This should trigger a 'PartitionCreated' event"
    else
        if echo "$result" | grep -q "AlreadyExistsException"; then
            print_warning "Partition already exists. Trying to update instead..."
            update_existing_partition "$year" "$month"
        else
            print_error "Failed to create partition: $result"
            return 1
        fi
    fi
}

# Function to update an existing partition
update_existing_partition() {
    local year=${1:-2025}
    local month=${2:-01}
    
    print_header "Updating Existing Partition: year=$year/month=$month"
    
    local partition_json='{
        "Values": ["'$year'", "'$month'"],
        "StorageDescriptor": {
            "Location": "s3://'$S3_BUCKET'/sales-data/year='$year'/month='$month'/",
            "InputFormat": "org.apache.hadoop.hive.ql.io.parquet.MapredParquetInputFormat",
            "OutputFormat": "org.apache.hadoop.hive.ql.io.parquet.MapredParquetOutputFormat",
            "SerdeInfo": {
                "SerializationLibrary": "org.apache.hadoop.hive.ql.io.parquet.serde.ParquetHiveSerDe",
                "Parameters": {
                    "serialization.format": "1",
                    "updated_at": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'"
                }
            },
            "Columns": [
                {"Name": "transaction_id", "Type": "bigint"},
                {"Name": "customer_id", "Type": "string"},
                {"Name": "product_name", "Type": "string"},
                {"Name": "amount", "Type": "decimal(10,2)"},
                {"Name": "transaction_date", "Type": "date"},
                {"Name": "region", "Type": "string"}
            ]
        }
    }'
    
    local result=$(aws --endpoint-url="$LOCALSTACK_ENDPOINT" glue update-partition \
        --database-name "$DATABASE_NAME" \
        --table-name "$TABLE_NAME" \
        --partition-to-update '{"Values": ["'$year'", "'$month'"]}' \
        --partition-input "$partition_json" \
        --output json 2>&1)
    
    if [ $? -eq 0 ]; then
        print_success "Partition year=$year/month=$month updated successfully"
        echo "This should trigger a 'PartitionModified' event"
    else
        print_error "Failed to update partition: $result"
        return 1
    fi
}

# Function to check for SQS messages after partition operations
check_for_events() {
    print_header "Checking for Generated Events"
    
    print_info "Waiting 10 seconds for events to propagate..."
    sleep 10
    
    print_info "Checking SQS queue for messages..."
    local messages=$(aws --endpoint-url="$LOCALSTACK_ENDPOINT" sqs receive-message \
        --queue-url "$MAIN_QUEUE_URL" \
        --max-number-of-messages 10 \
        --wait-time-seconds 5 \
        --output json 2>/dev/null)
    
    if [ $? -eq 0 ] && [ "$messages" != "null" ] && [ "$messages" != "{}" ]; then
        local count=$(echo "$messages" | jq '.Messages | length' 2>/dev/null || echo "0")
        if [ "$count" -gt 0 ]; then
            print_success "Found $count event messages in SQS queue!"
            echo -e "\n${YELLOW}Event Messages:${NC}"
            echo "$messages" | jq '.Messages[] | {MessageId, Body}' 2>/dev/null || echo "$messages"
        else
            print_warning "No messages found in SQS queue"
        fi
    else
        print_warning "No messages found in SQS queue"
    fi
    
    # Also check DLQ
    print_info "Checking Dead Letter Queue..."
    local dlq_url=$(terraform output -raw dlq_url 2>/dev/null)
    if [ -n "$dlq_url" ]; then
        local dlq_messages=$(aws --endpoint-url="$LOCALSTACK_ENDPOINT" sqs receive-message \
            --queue-url "$dlq_url" \
            --max-number-of-messages 5 \
            --wait-time-seconds 2 \
            --output json 2>/dev/null)
        
        if [ $? -eq 0 ] && [ "$dlq_messages" != "null" ] && [ "$dlq_messages" != "{}" ]; then
            local dlq_count=$(echo "$dlq_messages" | jq '.Messages | length' 2>/dev/null || echo "0")
            if [ "$dlq_count" -gt 0 ]; then
                print_warning "Found $dlq_count messages in Dead Letter Queue (processing errors)"
            else
                print_success "No messages in Dead Letter Queue"
            fi
        else
            print_success "No messages in Dead Letter Queue"
        fi
    fi
}

# Function to create sample data file (optional)
create_sample_data() {
    local year=${1:-2025}
    local month=${2:-08}
    
    print_header "Creating Sample Data File"
    
    # Create a simple JSON sample data file
    local sample_data='[
        {"transaction_id": 12345, "customer_id": "CUST_001", "product_name": "Widget A", "amount": 99.99, "transaction_date": "2025-08-09", "region": "US-East"},
        {"transaction_id": 12346, "customer_id": "CUST_002", "product_name": "Widget B", "amount": 149.50, "transaction_date": "2025-08-09", "region": "US-West"}
    ]'
    
    echo "$sample_data" > sample_data.json
    
    print_info "Uploading sample data to S3..."
    aws --endpoint-url="$LOCALSTACK_ENDPOINT" s3 cp sample_data.json \
        s3://$S3_BUCKET/sales-data/year=$year/month=$month/sample_data.json \
        2>/dev/null && \
        print_success "Sample data uploaded to S3" || \
        print_warning "Could not upload sample data"
    
    rm -f sample_data.json
}

# Function to run full end-to-end test
run_full_e2e_test() {
    print_info "Running Full End-to-End Glue Partition Event Test"
    echo -e "${BLUE}================================================================${NC}"
    
    # Step 1: List current state
    list_glue_resources
    echo ""
    list_s3_structure
    echo ""
    
    # Step 2: Create new partition (should trigger PartitionCreated event)
    create_new_partition "2025" "09"
    echo ""
    
    # Step 3: Create sample data
    create_sample_data "2025" "09"
    echo ""
    
    # Step 4: Update existing partition (should trigger PartitionModified event)
    update_existing_partition "2025" "01"
    echo ""
    
    # Step 5: Check for events
    check_for_events
    echo ""
    
    # Step 6: Create another partition with different values
    create_new_partition "2025" "10"
    echo ""
    
    # Step 7: Final check
    print_header "Final State Check"
    list_glue_resources
    echo ""
    check_for_events
    
    echo -e "${BLUE}================================================================${NC}"
    print_success "End-to-End test completed!"
    echo ""
    print_info "Next steps:"
    echo "1. Check Lambda logs: docker logs \$(docker ps -q --filter ancestor=localstack/localstack) | grep lambda"
    echo "2. Verify partition events were processed by Lambda"
    echo "3. Check CloudWatch alarms if monitoring is enabled"
}

# Function to show usage
show_usage() {
    echo -e "${BLUE}End-to-End Glue Partition Event Testing${NC}"
    echo ""
    echo "Usage: $0 [COMMAND] [OPTIONS]"
    echo ""
    echo "Commands:"
    echo "  list-resources       List existing Glue databases, tables, and partitions"
    echo "  list-s3             List S3 bucket contents"
    echo "  create-partition    Create a new partition (triggers PartitionCreated event)"
    echo "  update-partition    Update existing partition (triggers PartitionModified event)"
    echo "  check-events        Check SQS queues for partition events"
    echo "  create-sample-data  Create and upload sample data file"
    echo "  full-test           Run complete end-to-end test"
    echo "  help                Show this help message"
    echo ""
    echo "Examples:"
    echo "  $0 create-partition              # Create partition for current month"
    echo "  $0 create-partition 2025 12     # Create partition for December 2025"
    echo "  $0 update-partition 2024 01     # Update January 2024 partition"
    echo "  $0 full-test                    # Run complete test suite"
    echo ""
}

# Main script logic
main() {
    local command=${1:-help}
    local year=${2:-$(date +%Y)}
    local month=${3:-$(date +%m)}
    
    case $command in
        "list-resources")
            get_terraform_outputs
            list_glue_resources
            ;;
        "list-s3")
            get_terraform_outputs
            list_s3_structure
            ;;
        "create-partition")
            get_terraform_outputs
            create_new_partition "$year" "$month"
            ;;
        "update-partition")
            get_terraform_outputs
            update_existing_partition "$year" "$month"
            ;;
        "check-events")
            get_terraform_outputs
            check_for_events
            ;;
        "create-sample-data")
            get_terraform_outputs
            create_sample_data "$year" "$month"
            ;;
        "full-test")
            get_terraform_outputs
            run_full_e2e_test
            ;;
        "help"|*)
            show_usage
            ;;
    esac
}

main "$@"
