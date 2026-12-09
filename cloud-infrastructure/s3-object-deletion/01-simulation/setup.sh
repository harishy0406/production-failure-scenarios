#!/usr/bin/env bash
# Sandbox Setup: starts LocalStack S3 and creates test bucket.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "=== [1/4] Starting LocalStack container ==="
docker compose up -d

echo "=== [2/4] Waiting for LocalStack to be ready ==="
sleep 5

# Wait for LocalStack health
for _ in {1..30}; do
    if grep -q '"s3": "running"' < <(curl -s http://localhost:4566/_localstack/health); then
        echo "LocalStack S3 is ready"
        break
    fi
    sleep 1
done

echo "=== [3/4] Creating test bucket ==="
aws --endpoint-url=http://localhost:4566 s3 mb s3://ml-artifacts-prod

echo "=== [4/4] Disabling versioning (simulates misconfigured production bucket) ==="
aws --endpoint-url=http://localhost:4566 s3api put-bucket-versioning \
    --bucket ml-artifacts-prod \
    --versioning-configuration Status=Suspended

echo "Sandbox environment ready. Run ./populate-bucket.sh to add test objects."