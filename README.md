# AWS Glue Partition Event Processor

Infraestructura modular completa para procesar eventos de particiones de AWS Glue usando **EventBridge**, **SQS** y **Lambda**. Incluye despliegue por fases, testing exhaustivo y compatibilidad con LocalStack para desarrollo local.

## 🏗️ Arquitectura

```
AWS Glue Database & Table
    (with partitions)
           │
    Partition Events
    (Create/Modify)
           │
           ▼
   EventBridge Rule
  (Glue partition filter)
           │
   Input Transformer
           │
           ▼
      SQS Queue
   (KMS encrypted + DLQ)
           │
           ▼
    Lambda Function
   (Event processor)
           │
           ▼
   CloudWatch Logs
    (Monitoring)
```

### Componentes

- **EventBridge Rule**: Captura eventos de `aws.glue` con filtro para `PartitionCreated`/`PartitionModified`
- **Input Transformer**: Reformatea eventos para procesamiento simplificado
- **SQS Queue**: Cola con KMS encryption y Dead Letter Queue para manejo de errores
- **Lambda Function**: Procesador de eventos con logging detallado
- **Glue Resources**: Base de datos y tabla de ejemplo para testing
- **Monitoring**: CloudWatch Logs para observabilidad completa

## 📦 Estructura Modular

```
├── main.tf                     # Orquestador principal
├── modules/
│   ├── kms/                   # Gestión de claves KMS
│   ├── sqs/                   # Queue + DLQ configuration
│   ├── eventbridge/           # Rules + Input Transformer
│   ├── lambda/                # Function + IAM roles
│   ├── glue/                  # Database + Table samples
│   └── monitoring/            # CloudWatch configuration
├── lambda/
│   ├── handler.py            # Lambda function code
│   └── backup/               # Versiones anteriores
├── test-examples.sh          # Suite completa de testing
├── test-e2e-glue.sh         # Testing end-to-end específico
└── phase*.tfvars            # Configuración por fases
```

## 🚀 Despliegue por Fases

### Fase 1: Infraestructura Base (KMS + SQS + EventBridge)

```bash
terraform apply -var-file="phase1-kms-sqs.tfvars"
```

**Recursos creados:**
- KMS Key para encriptación
- SQS Queue principal + Dead Letter Queue
- EventBridge Rule con Input Transformer
- IAM roles y políticas básicas

### Fase 2: Lambda Function

```bash
terraform apply -var-file="phase2-lambda.tfvars"
```

**Recursos añadidos:**
- Lambda Function con código de procesamiento
- IAM roles específicos para Lambda
- CloudWatch Log Group

### Fase 3: Integración Lambda-SQS

```bash
terraform apply -var-file="phase3-lambda-sqs.tfvars"
```

**Recursos añadidos:**
- Event Source Mapping (SQS → Lambda)
- Permisos para procesamiento de mensajes

### Fase 4: Pipeline Completo

```bash
terraform apply -var-file="phase4-complete-pipeline.tfvars"
```

**Recursos añadidos:**
- Glue Database y Table de ejemplo
- Monitoreo completo
- Pipeline end-to-end funcional

## 🧪 Testing Completo

### 1. Suite de Testing Automatizada

```bash
# Ejecutar todos los tests
./test-examples.sh all

# Tests individuales
./test-examples.sh eventbridge    # Simulación de EventBridge
./test-examples.sh sqs           # Mensaje directo a SQS
./test-examples.sh lambda        # Invocación directa de Lambda
./test-examples.sh e2e           # Testing end-to-end

# Verificar infraestructura
./test-examples.sh verify
```

### 2. Método 1: Simulación de EventBridge

**Envía un evento simulado de Glue a EventBridge:**

```bash
# El script crea automáticamente este evento:
{
  "Source": "aws.glue",
  "DetailType": "Glue Data Catalog Table State Change", 
  "Detail": {
    "databaseName": "test_event_database",
    "tableName": "test_event_table", 
    "partitionColumns": ["year=2025", "month=12"],
    "typeOfChange": "PartitionCreated"
  }
}
```

**Flujo completo**: EventBridge → Input Transformer → SQS → Lambda

### 3. Método 2: Mensaje Directo a SQS

**Envía mensaje procesado directamente a SQS:**

```bash
# Formato del mensaje enviado a SQS:
{
  "eventId": "test-direct-event-123456",
  "eventInfo": {
    "account": "000000000000",
    "detailType": "Glue Data Catalog Table State Change",
    "region": "us-east-1",
    "source": "aws.glue"
  },
  "glueInfo": {
    "changeType": "PartitionCreated",
    "database": "test_event_database",
    "partition": ["year=2025", "month=12"],
    "table": "test_event_table"
  }
}
```

**Flujo**: SQS → Lambda (saltea EventBridge)

### 4. Método 3: Invocación Directa de Lambda

**Invoca Lambda directamente con payload de prueba:**

```bash
# Payload de prueba:
{
  "test": "direct lambda invoke",
  "timestamp": "2025-08-09T15:30:00Z"
}
```

**Flujo**: Lambda solamente (testing de función aislada)

### 5. Método 4: End-to-End con Glue Real

**Usa script específico para testing completo:**

```bash
# Crear partición real en Glue
./test-e2e-glue.sh create-partition 2025 08

# Verificar eventos generados
./test-e2e-glue.sh check-events

# Listar recursos de Glue
./test-e2e-glue.sh list-resources
```

## 🔍 Monitoreo y Logs

### Ver Logs de Lambda

```bash
# LocalStack
aws --endpoint-url=http://localhost:4566 logs describe-log-streams \
  --log-group-name "/aws/lambda/glue-event-processor-glue-event-processor"

# AWS Real
aws logs describe-log-streams \
  --log-group-name "/aws/lambda/glue-event-processor-glue-event-processor"
```

### Mensajes en SQS

```bash
# LocalStack - Recibir mensajes
aws --endpoint-url=http://localhost:4566 sqs receive-message \
  --queue-url "http://sqs.us-east-1.localhost.localstack.cloud:4566/000000000000/glue-event-processor-glue-events-queue"

# AWS Real
aws sqs receive-message \
  --queue-url "https://sqs.us-east-1.amazonaws.com/ACCOUNT-ID/glue-event-processor-glue-events-queue"
```

### Métricas de CloudWatch

```bash
# Ver métricas de Lambda
aws cloudwatch get-metric-statistics \
  --namespace "AWS/Lambda" \
  --metric-name "Invocations" \
  --dimensions Name=FunctionName,Value=glue-event-processor-glue-event-processor \
  --start-time 2025-08-09T00:00:00Z \
  --end-time 2025-08-09T23:59:59Z \
  --period 300 \
  --statistics Sum
```

## 🌍 Uso en AWS Real vs LocalStack

### LocalStack (Desarrollo)

```bash
# Configurar endpoints
export AWS_ENDPOINT_URL=http://localhost:4566

# Desplegar
terraform apply -var-file="phase4-complete-pipeline.tfvars"

# Testing
./test-examples.sh all
```

**Limitaciones conocidas en LocalStack:**
- Input Transformer no reemplaza variables correctamente
- Glue partition events no se generan automáticamente
- Algunas métricas de CloudWatch limitadas

### AWS Real (Producción)

```bash
# Sin endpoint específico
unset AWS_ENDPOINT_URL

# Configurar perfil AWS
aws configure --profile production

# Desplegar
terraform apply -var-file="phase4-complete-pipeline.tfvars"
```

## 📋 Crear Partición Real en AWS Glue

### Usando AWS CLI

```bash
# Crear partición que triggerará el evento
aws glue create-partition \
  --database-name "glue_event_processor_database" \
  --table-name "glue_event_processor_table" \
  --partition-input '{
    "Values": ["2025", "08"],
    "StorageDescriptor": {
      "Columns": [
        {"Name": "id", "Type": "bigint"},
        {"Name": "data", "Type": "string"}
      ],
      "Location": "s3://your-bucket/data/year=2025/month=08/",
      "InputFormat": "org.apache.hadoop.mapred.TextInputFormat",
      "OutputFormat": "org.apache.hadoop.hive.ql.io.HiveIgnoreKeyTextOutputFormat",
      "SerdeInfo": {
        "SerializationLibrary": "org.apache.hadoop.hive.serde2.lazy.LazySimpleSerDe"
      }
    }
  }'
```

### Usando Terraform

```hcl
resource "aws_glue_partition" "test_partition" {
  database_name = "glue_event_processor_database"
  table_name    = "glue_event_processor_table"

  partition_values = ["2025", "08"]

  storage_descriptor {
    columns {
      name = "id"
      type = "bigint"
    }
    columns {
      name = "data"  
      type = "string"
    }

    location      = "s3://your-bucket/data/year=2025/month=08/"
    input_format  = "org.apache.hadoop.mapred.TextInputFormat"
    output_format = "org.apache.hadoop.hive.ql.io.HiveIgnoreKeyTextOutputFormat"
    
    ser_de_info {
      serialization_library = "org.apache.hadoop.hive.serde2.lazy.LazySimpleSerDe"
    }
  }
}
```

### Usando Python (boto3)

```python
import boto3

glue = boto3.client('glue')

response = glue.create_partition(
    DatabaseName='glue_event_processor_database',
    TableName='glue_event_processor_table',
    PartitionInput={
        'Values': ['2025', '08'],
        'StorageDescriptor': {
            'Columns': [
                {'Name': 'id', 'Type': 'bigint'},
                {'Name': 'data', 'Type': 'string'}
            ],
            'Location': 's3://your-bucket/data/year=2025/month=08/',
            'InputFormat': 'org.apache.hadoop.mapred.TextInputFormat',
            'OutputFormat': 'org.apache.hadoop.hive.ql.io.HiveIgnoreKeyTextOutputFormat',
            'SerdeInfo': {
                'SerializationLibrary': 'org.apache.hadoop.hive.serde2.lazy.LazySimpleSerDe'
            }
        }
    }
)

print(f"Partition created: {response['PartitionError']}")
```

## 🔧 Configuración

### Variables Principales

```hcl
# main.tf configuración
variable "environment" {
  description = "Environment name"
  type        = string
  default     = "dev"
}

variable "project_name" {
  description = "Project name for resource naming"
  type        = string
  default     = "glue-event-processor"
}

# Control de módulos por fase
variable "create_kms" { default = false }
variable "create_sqs" { default = false }
variable "create_eventbridge" { default = false }
variable "create_lambda" { default = false }
variable "create_lambda_sqs_mapping" { default = false }
variable "create_glue" { default = false }
variable "create_monitoring" { default = false }
```

### LocalStack Específico

```hcl
# main.tf - Configuración LocalStack
provider "aws" {
  access_key                  = "test"
  secret_key                  = "test"
  region                     = "us-east-1"
  s3_use_path_style          = true  # Crítico para LocalStack
  skip_credentials_validation = true
  skip_metadata_api_check    = true
  skip_requesting_account_id = true

  endpoints {
    kms        = "http://localhost:4566"
    sqs        = "http://localhost:4566"
    events     = "http://localhost:4566"
    lambda     = "http://localhost:4566"
    glue       = "http://localhost:4566"
    logs       = "http://localhost:4566"
    iam        = "http://localhost:4566"
  }
}
```

## 🐛 Troubleshooting

### Problemas Comunes

**1. Lambda no recibe mensajes de SQS**

```bash
# Verificar Event Source Mapping
aws lambda list-event-source-mappings \
  --function-name glue-event-processor-glue-event-processor

# Verificar permisos IAM
aws iam get-role-policy \
  --role-name glue-event-processor-lambda-role \
  --policy-name SQSAccessPolicy
```

**2. EventBridge no envía eventos a SQS**

```bash
# Verificar regla de EventBridge
aws events describe-rule --name glue-event-processor-glue-partition-events

# Verificar targets de la regla
aws events list-targets-by-rule --rule glue-event-processor-glue-partition-events
```

**3. Input Transformer no funciona en LocalStack**

```bash
# Verificar evento original vs transformado
aws events put-events --entries file://test-glue-event.json

# Limitación conocida: usar mensaje directo a SQS como workaround
./test-examples.sh sqs
```

**4. Partición no genera evento**

```bash
# Verificar que la tabla existe
aws glue get-table --database-name glue_event_processor_database --name glue_event_processor_table

# Crear partición manualmente
aws glue create-partition --database-name glue_event_processor_database --table-name glue_event_processor_table --partition-input file://partition.json
```

### Logs de Debug

```bash
# Lambda logs detallados
aws logs filter-log-events \
  --log-group-name "/aws/lambda/glue-event-processor-glue-event-processor" \
  --start-time $(date -d '1 hour ago' +%s)000 \
  --filter-pattern "LAMBDA TRIGGERED"

# SQS queue attributes
aws sqs get-queue-attributes \
  --queue-url "YOUR_QUEUE_URL" \
  --attribute-names All
```

## 📚 Referencias

- [AWS EventBridge User Guide](https://docs.aws.amazon.com/eventbridge/latest/userguide/)
- [AWS Glue Events Reference](https://docs.aws.amazon.com/glue/latest/dg/aws-glue-api-catalog-events.html)
- [LocalStack Documentation](https://docs.localstack.cloud/)
- [Terraform AWS Provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)

## 🤝 Contribución

1. Fork el repositorio
2. Crea una rama feature (`git checkout -b feature/nueva-funcionalidad`)
3. Commit tus cambios (`git commit -am 'Añade nueva funcionalidad'`)
4. Push a la rama (`git push origin feature/nueva-funcionalidad`)
5. Crea un Pull Request

## 📄 Licencia

MIT License - ver archivo [LICENSE](LICENSE) para detalles.

---

**¡Pipeline completo de eventos de Glue partitions funcionando! 🎉**

Para empezar rápidamente:
```bash
terraform apply -var-file="phase4-complete-pipeline.tfvars"
./test-examples.sh all
```
