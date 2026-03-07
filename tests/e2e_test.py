import boto3

s3 = boto3.client("s3", endpoint_url="http://localhost:4566")

bucket = "input-image-bucket-dev-jayanthi"

s3.upload_file(
    "test.jpg",
    bucket,
    "test.jpg"
)

print("Image uploaded successfully")