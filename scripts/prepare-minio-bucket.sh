#!/bin/sh
# First install on the bundled MinIO service. Leave existing bucket policies intact.
set -eu
cd "$(dirname "$0")/.."
. ./.env
: "${S3_BUCKET:?Set S3_BUCKET in .env}"
docker compose config --quiet
printf '%s\n' 'Waiting for MinIO. You can cancel this wait with Ctrl+C.'
until docker compose exec -T minio curl -fsS --max-time 3 \
  http://127.0.0.1:9000/minio/health/ready >/dev/null 2>&1; do
  sleep 5
done

docker compose exec -T minio sh -se -- "$S3_BUCKET" <<'MINIO'
bucket="http://127.0.0.1:9000/$1"
signed() {
  # The generated credentials enter curl through stdin and stay inside the container.
  printf 'user = "%s:%s"\n' "$MINIO_ROOT_USER" "$MINIO_ROOT_PASSWORD" |
    curl --config - --silent --show-error --max-time 20 \
      --aws-sigv4 aws:amz:us-east-1:s3 \
      -H 'x-amz-content-sha256: e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855' "$@"
}
status=$(signed --head -o /dev/null -w '%{http_code}' "$bucket")
case "$status" in
  404) signed --fail -X PUT --data-binary '' "$bucket" >/dev/null ;;
  200) ;;
  *) echo "Bucket check failed (HTTP $status)." >&2; exit 1 ;;
esac
signed --fail --head "$bucket" >/dev/null
policy=$(signed -w ' HTTP:%{http_code}' "$bucket?policy=")
case "$policy" in
  *'<Code>NoSuchBucketPolicy</Code>'*' HTTP:404') ;;
  *) echo 'Cannot confirm that the bucket has no sharing policy.' >&2; exit 1 ;;
esac
printf 'Private bucket ready: %s\n' "$1"
MINIO
