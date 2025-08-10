import json
import logging

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

def lambda_handler(event, context):
    try:
        print(f"Complete Event: {json.dumps(event, indent=2, default=str)}")
        
        if 'Records' in event:
            for i, record in enumerate(event['Records']):
                print(f"Record: {json.dumps(record, indent=2, default=str)}")
                
                if 'body' in record:
                    print(f"Message Body (raw): {record['body']}")
                    try:
                        parsed_body = json.loads(record['body'])
                        print(f"Message Body (parsed): {json.dumps(parsed_body, indent=2)}")
                    except json.JSONDecodeError:
                        print("Message body is not valid JSON")
        
        return {
            'statusCode': 200,
            'body': json.dumps('Event logged successfully')
        }
        
    except Exception as e:
        print(f"❌ ERROR: {str(e)}")
        print(f"Error details: {type(e).__name__}")
        import traceback
        print(f"Traceback: {traceback.format_exc()}")
        
        return {
            'statusCode': 500,
            'body': json.dumps(f'Error: {str(e)}')
        }
