#!/bin/bash

set -e

ENDPOINT=http://localhost:4566
ACCOUNT=000000000000
REGION=us-east-1

INPUT_BUCKET=input-image-bucket-dev-jayanthi
PROCESSED_BUCKET=processed-image-bucket-dev-jayanthi

echo "Creating S3 buckets..."

aws --endpoint-url=$ENDPOINT s3 mb s3://$INPUT_BUCKET || true
aws --endpoint-url=$ENDPOINT s3 mb s3://$PROCESSED_BUCKET || true

echo "Creating SQS queues..."

aws --endpoint-url=$ENDPOINT sqs create-queue --queue-name ImageProcessedQueue || true
aws --endpoint-url=$ENDPOINT sqs create-queue --queue-name DLQProcessorErrors || true
aws --endpoint-url=$ENDPOINT sqs create-queue --queue-name DLQProcessedMessages || true

QUEUE_URL=$ENDPOINT/$ACCOUNT/ImageProcessedQueue

echo "Creating DynamoDB table..."

aws --endpoint-url=$ENDPOINT dynamodb create-table \
--table-name ImageMetadataTable \
--attribute-definitions AttributeName=originalKey,AttributeType=S \
--key-schema AttributeName=originalKey,KeyType=HASH \
--billing-mode PAY_PER_REQUEST || true

echo "Creating IAM role..."

aws --endpoint-url=$ENDPOINT iam create-role \
--role-name lambda-role \
--assume-role-policy-document '{
"Version":"2012-10-17",
"Statement":[
{
"Effect":"Allow",
"Principal":{"Service":"lambda.amazonaws.com"},
"Action":"sts:AssumeRole"
}
]
}' || true

ROLE_ARN=arn:aws:iam::$ACCOUNT:role/lambda-role

echo "Packaging ImageProcessorLambda..."

cd src/image_processor
zip -r image_processor.zip . > /dev/null
cd ../..

echo "Deploying ImageProcessorLambda..."

aws --endpoint-url=$ENDPOINT lambda create-function \
--function-name ImageProcessorLambda \
--runtime python3.9 \
--handler app.handler \
--role $ROLE_ARN \
--zip-file fileb://src/image_processor/image_processor.zip \
--environment Variables="{TARGET_WIDTH=200,WATERMARK_TEXT=Demo,PROCESSED_BUCKET_NAME=$PROCESSED_BUCKET,SQS_QUEUE_URL=$QUEUE_URL}" || true

echo "Packaging MetadataUpdaterLambda..."

cd src/metadata_updater
zip -r metadata_updater.zip . > /dev/null
cd ../..

echo "Deploying MetadataUpdaterLambda..."

aws --endpoint-url=$ENDPOINT lambda create-function \
--function-name MetadataUpdaterLambda \
--runtime python3.9 \
--handler app.handler \
--role $ROLE_ARN \
--zip-file fileb://src/metadata_updater/metadata_updater.zip \
--environment Variables="{DYNAMODB_TABLE_NAME=ImageMetadataTable}" || true

echo "Allowing S3 to invoke Lambda..."

aws --endpoint-url=$ENDPOINT lambda add-permission \
--function-name ImageProcessorLambda \
--statement-id s3invoke \
--action lambda:InvokeFunction \
--principal s3.amazonaws.com \
--source-arn arn:aws:s3:::$INPUT_BUCKET || true

echo "Configuring S3 trigger..."

aws --endpoint-url=$ENDPOINT s3api put-bucket-notification-configuration \
--bucket $INPUT_BUCKET \
--notification-configuration '{
"LambdaFunctionConfigurations":[
{
"LambdaFunctionArn":"arn:aws:lambda:us-east-1:000000000000:function:ImageProcessorLambda",
"Events":["s3:ObjectCreated:*"]
}
]
}'

echo "Connecting SQS to MetadataUpdaterLambda..."

aws --endpoint-url=$ENDPOINT lambda create-event-source-mapping \
--function-name MetadataUpdaterLambda \
--event-source-arn arn:aws:sqs:$REGION:$ACCOUNT:ImageProcessedQueue || true

echo "Setup completed successfully!"