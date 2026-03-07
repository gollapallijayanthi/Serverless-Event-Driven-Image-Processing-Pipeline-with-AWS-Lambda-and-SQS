import json
import boto3
import os
from PIL import Image, ImageDraw
from io import BytesIO

s3 = boto3.client("s3")
sqs = boto3.client("sqs")

TARGET_WIDTH = int(os.environ.get("TARGET_WIDTH", 200))
WATERMARK_TEXT = os.environ.get("WATERMARK_TEXT", "© MyCompany")
QUEUE_URL = os.environ.get("SQS_QUEUE_URL")
PROCESSED_BUCKET = os.environ.get("PROCESSED_BUCKET_NAME")

def handler(event, context):

    record = event['Records'][0]
    bucket = record['s3']['bucket']['name']
    key = record['s3']['object']['key']

    obj = s3.get_object(Bucket=bucket, Key=key)
    image = Image.open(BytesIO(obj['Body'].read()))

    w_percent = TARGET_WIDTH / float(image.size[0])
    height = int((float(image.size[1]) * float(w_percent)))

    image = image.resize((TARGET_WIDTH, height))

    draw = ImageDraw.Draw(image)
    draw.text((10,10), WATERMARK_TEXT)

    buffer = BytesIO()
    image.save(buffer, "PNG")

    processed_key = "resized_" + key

    s3.put_object(
        Bucket=PROCESSED_BUCKET,
        Key=processed_key,
        Body=buffer.getvalue()
    )

    message = {
        "originalKey": key,
        "processedKey": processed_key,
        "status": "SUCCESS"
    }

    sqs.send_message(
        QueueUrl=QUEUE_URL,
        MessageBody=json.dumps(message)
    )

    return {"statusCode":200}