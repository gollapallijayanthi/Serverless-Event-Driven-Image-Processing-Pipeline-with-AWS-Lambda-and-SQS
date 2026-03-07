# Serverless Event-Driven Image Processing Pipeline with AWS Lambda and SQS

## Overview

This project implements a **serverless, event-driven image processing pipeline** using AWS services. The system automatically processes images when they are uploaded to an S3 bucket, resizes them, adds a watermark, and stores metadata about the processed images in a DynamoDB table.

The architecture demonstrates how modern cloud systems use **event-driven patterns** to build scalable, loosely coupled applications.

The pipeline is implemented using:

* **Amazon S3** – object storage and event triggers
* **AWS Lambda** – serverless compute for image processing
* **Amazon SQS** – asynchronous message queue
* **Amazon DynamoDB** – metadata storage
* **Docker + LocalStack** – local simulation of AWS services

---

# Architecture

```
User Upload
     │
     ▼
S3 Input Bucket
     │
     ▼
ImageProcessorLambda
(resize + watermark)
     │
     ▼
Processed Image → S3 Processed Bucket
     │
     ▼
SQS Queue (ImageProcessedQueue)
     │
     ▼
MetadataUpdaterLambda
     │
     ▼
DynamoDB Table (ImageMetadataTable)
```

---

# Project Structure

```
image-processing-pipeline
│
├── infra/
│   └── main.yaml
│
├── src/
│   ├── image_processor/
│   │   ├── app.py
│   │   └── requirements.txt
│   │
│   ├── metadata_updater/
│   │   └── app.py
│
├── tests/
│   └── e2e_test.py
│
├── docker-compose.yml
├── setup.sh
├── test.jpg
└── README.md
```

---

# Features

* Event-driven serverless architecture
* Automatic image resizing and watermarking
* Asynchronous processing using SQS
* Metadata persistence in DynamoDB
* Local AWS simulation using LocalStack
* End-to-end testing with Python

---

# Prerequisites

Make sure the following are installed:

* Docker
* Python 3.x
* AWS CLI
* Git

Verify installations:

```
docker --version
python --version
aws --version
git --version
```

---

# Local Development Setup

## 1 Start LocalStack

Run:

```
docker-compose up
```

Wait until you see:

```
Ready.
```

---

## 2 Open New Terminal

Navigate to project folder:

```
cd image-processing-pipeline
```

---

## 3 Deploy Infrastructure

Run the setup script:

```
./setup.sh
```

This will create:

* S3 buckets
* SQS queues
* DynamoDB table
* Lambda functions
* IAM roles

---

## 4 Wait for Lambda Activation

```
aws --endpoint-url=http://localhost:4566 lambda wait function-active-v2 \
--function-name ImageProcessorLambda
```

---

## 5 Configure S3 Trigger

```
aws --endpoint-url=http://localhost:4566 s3api put-bucket-notification-configuration \
--bucket input-image-bucket-dev-jayanthi \
--notification-configuration '{
"LambdaFunctionConfigurations":[
{
"LambdaFunctionArn":"arn:aws:lambda:us-east-1:000000000000:function:ImageProcessorLambda",
"Events":["s3:ObjectCreated:*"]
}
]
}'
```

---

## 6 Create SQS → Lambda Trigger

```
aws --endpoint-url=http://localhost:4566 lambda create-event-source-mapping \
--function-name MetadataUpdaterLambda \
--event-source-arn arn:aws:sqs:us-east-1:000000000000:ImageProcessedQueue
```

Wait **5 seconds**.

---

# End-to-End Pipeline Test

## Upload Test Image

```
python tests/e2e_test.py
```

Expected output:

```
Image uploaded successfully
```

---

# Verify Results

## Check Processed Image

```
aws --endpoint-url=http://localhost:4566 s3 ls \
s3://processed-image-bucket-dev-jayanthi
```

Expected:

```
resized_test.jpg
```

---

## Check DynamoDB Metadata

```
aws --endpoint-url=http://localhost:4566 dynamodb scan \
--table-name ImageMetadataTable
```

Expected output:

```
{
 "originalKey": "test.jpg",
 "processedKey": "resized_test.jpg",
 "status": "SUCCESS"
}
```

---

# How the System Works

1. User uploads an image to the **input S3 bucket**
2. S3 triggers **ImageProcessorLambda**
3. Lambda downloads the image and:

   * resizes it
   * adds watermark
4. Processed image is uploaded to the **processed S3 bucket**
5. Lambda sends metadata to **SQS queue**
6. **MetadataUpdaterLambda** consumes the message
7. Metadata is stored in **DynamoDB**

This architecture ensures:

* scalability
* loose coupling
* reliability
* asynchronous processing

---



