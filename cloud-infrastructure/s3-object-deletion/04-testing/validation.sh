#!/usr/bin/env bash
# Validation Script: Verifies S3 object recovery and application health.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR/../.."

ENDPOINT="--endpoint-url=http://localhost:4566"
BUCKET="ml-artifacts-prod"
PREFIX="models/v3.2/"

echo "=== [1/4] Verifying model artifact exists ==="
if aws "$ENDPOINT" s3api head-object --bucket $BUCKET --key ${PREFIX}model.pkl > /dev/null 2>&1; then
    echo "PASS: model.pkl exists"
else
    echo "FAIL: model.pkl missing"
    exit 1
fi

echo "=== [2/4] Verifying config exists ==="
if aws "$ENDPOINT" s3api head-object --bucket $BUCKET --key ${PREFIX}config.yaml > /dev/null 2>&1; then
    echo "PASS: config.yaml exists"
else
    echo "FAIL: config.yaml missing"
    exit 1
fi

echo "=== [3/4] Verifying object content integrity ==="
aws "$ENDPOINT" s3 cp s3://$BUCKET/${PREFIX}model.pkl /tmp/verify_model.pkl
if grep -q "model_version: \"v3.2\"" /tmp/verify_model.pkl; then
    echo "PASS: model content matches expected version"
else
    echo "FAIL: model content mismatch"
    exit 1
fi

aws "$ENDPOINT" s3 cp s3://$BUCKET/${PREFIX}config.yaml /tmp/verify_config.yaml
if grep -q "version: \"v3.2\"" /tmp/verify_config.yaml; then
    echo "PASS: config content matches expected version"
else
    echo "FAIL: config content mismatch"
    exit 1
fi

echo "=== [4/4] Verifying lifecycle policy is corrected ==="
LIFECYCLE=$(aws "$ENDPOINT" s3api get-bucket-lifecycle-configuration --bucket $BUCKET --output json)
DAYS=$(echo "$LIFECYCLE" | jq -r '.Rules[0].Expiration.Days // 0')
if [[ "$DAYS" -eq 90 ]]; then
    echo "PASS: Lifecycle policy Expiration.Days = 90"
else
    echo "FAIL: Lifecycle policy Expiration.Days = $DAYS (expected 90)"
    exit 1
fi

echo ""
echo "=== ALL VALIDATIONS PASSED ==="
echo "S3 object recovery verified successfully."