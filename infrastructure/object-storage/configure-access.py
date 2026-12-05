"""Provision and verify the app identity on NourFrame's bundled MinIO server."""
import io
import json
import os
from uuid import uuid4

from minio import Minio, MinioAdmin
from minio.credentials import StaticProvider
from minio.error import S3Error


def configure(endpoint):
    bucket = os.environ["S3_BUCKET"]
    user = os.environ["S3_ACCESS_KEY"]
    secret = os.environ["S3_SECRET_KEY"]
    root = os.environ["MINIO_ROOT_USER"]
    if user == root:
        raise RuntimeError("Configure separate MinIO administrator and app accounts.")
    connection = dict(endpoint=endpoint, region=os.environ["S3_REGION"], secure=False)
    admin = MinioAdmin(**connection, credentials=StaticProvider(root, os.environ["MINIO_ROOT_PASSWORD"]))
    name = f"nourframe-{bucket}-attachments"
    arn = f"arn:aws:s3:::{bucket}"
    actions = sorted([
        "s3:GetBucketLocation", "s3:GetBucketPolicy", "s3:ListBucket", "s3:ListBucketVersions",
        "s3:GetObject", "s3:GetObjectVersion", "s3:PutObject", "s3:DeleteObject", "s3:DeleteObjectVersion",
    ])
    # Bundled MinIO checks GetBucketPolicy for its GetBucketAcl compatibility endpoint.
    expected = {"Version": "2012-10-17", "Statement": [
        {"Effect": "Allow", "Action": actions, "Resource": [arn, arn + "/*"]},
    ]}
    accounts = json.loads(admin.user_list())
    if user in accounts:
        account = json.loads(admin.user_info(user))
        if account.get("status") != "enabled" or account.get("memberOf") or account.get("policyName") not in (None, "", name):
            raise RuntimeError("The existing storage account has different access. Review it before continuing.")
    else:
        admin.user_add(user, secret)
        account = {}

    if name in json.loads(admin.policy_list()):
        existing = json.loads(admin.policy_info(name))
        for statement in existing["Statement"]:
            for field in ("Action", "Resource"):
                if isinstance(statement.get(field), list):
                    statement[field].sort()
        if existing != expected:
            raise RuntimeError("An existing storage policy with this name has different permissions.")
    else:
        admin.policy_add(name, policy=expected)
    if account.get("policyName") != name:
        admin.attach_policy([name], user=user)

    app = Minio(**connection, access_key=user, secret_key=secret)
    try:
        app.get_bucket_policy(bucket)
    except S3Error as exc:
        if exc.code != "NoSuchBucketPolicy":
            raise
    else:
        raise RuntimeError("The bucket has a sharing policy. Review it before continuing.")

    key = f".nourframe-check/{uuid4()}"
    data = b"NourFrame storage access check"
    upload = app.put_object(bucket, key, io.BytesIO(data), len(data))
    try:
        response = app.get_object(bucket, key)
        try:
            if response.read() != data:
                raise RuntimeError("The storage read check returned unexpected data.")
        finally:
            response.close()
            response.release_conn()
    finally:
        app.remove_object(bucket, key, version_id=upload.version_id)
    if any(app.list_objects(bucket, prefix=key, include_version=True)):
        raise RuntimeError("The storage check object still exists.")
    print(f"Storage access verified: {user} on {bucket}")


if __name__ == "__main__":
    configure("minio:9000")
