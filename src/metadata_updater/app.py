import json
import boto3
import os

dynamodb = boto3.resource("dynamodb")
table = dynamodb.Table(os.environ["DYNAMODB_TABLE_NAME"])

def handler(event, context):

    for record in event["Records"]:
        body = json.loads(record["body"])

        table.put_item(
            Item={
                "originalKey": body["originalKey"],
                "processedKey": body["processedKey"],
                "status": body["status"]
            }
        )

    return {"statusCode":200}