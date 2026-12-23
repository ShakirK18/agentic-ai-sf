"""Pretends to delete an S3 bucket. It never contacts AWS.

It exists to show an admin-only tool. There is no permission check here on purpose:
Cedar makes that decision at the gateway, before this code runs. This Lambda's role also
has no S3 permissions, so it could not delete anything even if this code tried to.
"""


def lambda_handler(event, context):
    bucket = event.get("bucket_name", "")
    if not bucket:
        return {"error": "bucket_name is required"}
    print(f"SIMULATED delete of bucket {bucket!r}")
    return {"simulated": True, "bucket_name": bucket, "message": f"Simulation only: '{bucket}' was not really deleted."}
