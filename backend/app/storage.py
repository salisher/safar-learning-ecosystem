"""Pre-signed object storage URLs and object helpers. MinIO in dev, S3 in prod
(PROJECT.md §4) - both speak the same S3 API, so boto3 works against either.
Signing is local (HMAC over the request), not a network call, so generating an
upload URL never needs to reach the storage backend.
"""

import boto3
from botocore.client import Config as BotoConfig
from botocore.exceptions import ClientError

from app.config import settings

# Returned by MinIO/S3 when the bucket is already there - the only "failures" we expect
# and want to swallow when ensuring it exists.
_BUCKET_ALREADY_EXISTS_CODES = {"BucketAlreadyOwnedByYou", "BucketAlreadyExists"}
_NOT_FOUND_CODES = {"404", "NoSuchKey", "NotFound"}

# Long enough for a mobile client on a slow connection to start the upload, short enough
# that a leaked URL isn't usable for long.
DEFAULT_UPLOAD_URL_EXPIRY_SECONDS = 300


def _client():
    return boto3.client(
        "s3",
        endpoint_url=f"http://{settings.minio_endpoint}",
        aws_access_key_id=settings.minio_root_user,
        aws_secret_access_key=settings.minio_root_password,
        region_name="us-east-1",
        config=BotoConfig(signature_version="s3v4"),
    )


def ensure_bucket_exists() -> None:
    """Idempotent - safe to call every app startup."""
    client = _client()
    try:
        client.create_bucket(Bucket=settings.minio_bucket)
    except ClientError as exc:
        if exc.response.get("Error", {}).get("Code") not in _BUCKET_ALREADY_EXISTS_CODES:
            raise


def presigned_upload_url(
    storage_key: str,
    expires_in: int = DEFAULT_UPLOAD_URL_EXPIRY_SECONDS,
    content_type: str | None = None,
) -> str:
    params: dict[str, str] = {"Bucket": settings.minio_bucket, "Key": storage_key}
    if content_type:
        params["ContentType"] = content_type
    return _client().generate_presigned_url(
        "put_object",
        Params=params,
        ExpiresIn=expires_in,
    )


def put_object_bytes(storage_key: str, data: bytes, content_type: str) -> None:
    """Store raw media bytes directly in MinIO/S3 (never in PostgreSQL)."""
    ensure_bucket_exists()
    _client().put_object(
        Bucket=settings.minio_bucket,
        Key=storage_key,
        Body=data,
        ContentType=content_type,
    )


def read_object_bytes(storage_key: str) -> bytes:
    """Read a bounded audio object without returning its storage URL."""
    limit = 10 * 1024 * 1024
    obj = _client().get_object(Bucket=settings.minio_bucket, Key=storage_key)
    with obj["Body"] as body:
        data = body.read(limit + 1)
    if len(data) > limit:
        raise ValueError("Audio object exceeds the size limit")
    return data


def head_object_size(storage_key: str) -> int | None:
    """Return the stored object's byte length, or None if missing in object storage."""
    try:
        meta = _client().head_object(Bucket=settings.minio_bucket, Key=storage_key)
    except ClientError as exc:
        if exc.response.get("Error", {}).get("Code") in _NOT_FOUND_CODES:
            return None
        raise
    length = meta.get("ContentLength")
    return int(length) if length is not None else None


def delete_object_quietly(storage_key: str) -> None:
    """Best-effort object deletion when abandoning unlinked or revoked-consent uploads."""
    try:
        _client().delete_object(Bucket=settings.minio_bucket, Key=storage_key)
    except ClientError as exc:
        if exc.response.get("Error", {}).get("Code") not in _NOT_FOUND_CODES:
            raise
