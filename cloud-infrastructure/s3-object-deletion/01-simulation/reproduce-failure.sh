#!/usr/bin/env bash
# Reproduce Failure: Apply faulty lifecycle policy that deletes objects after 1 day.
# In this simulation, we'll apply the policy and then manually trigger expiration
# (since LocalStack lifecycle runs async, we simulate by direct deletion).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

ENDPOINT="--endpoint-url=http://localhost:4566"
BUCKET="ml-artifacts-prod"

echo "=== [1/3] Applying faulty lifecycle policy (Expiration: 1 day) ==="
cat > /tmp/lifecycle-bad.json << 'EOF'
{
  "Rules": [
    {
      "ID": "ExpireOldModels",
      "Status": "Enabled",
      "Filter": { "Prefix": "models/" },
      "Expiration": { "Days": 1 }
    }
  ]
}
EOF

aws "$ENDPOINT" s3api put-bucket-lifecycle-configuration \
    --bucket $BUCKET \
    --lifecycle-configuration file:///tmp/lifecycle-bad.json

echo "Lifecycle policy applied:"
aws "$ENDPOINT" s3api get-bucket-lifecycle-configuration --bucket $BUCKET

echo ""
echo "=== [2/3] Simulating lifecycle expiration by directly deleting objects ==="
echo "(LocalStack lifecycle evaluation is async; we simulate the effect)"

aws "$ENDPOINT" s3 rm s3://$BUCKET/models/v3.2/model.pkl
aws "$ENDPOINT" s3 rm s3://$BUCKET/models/v3.2/config.yaml

echo ""
echo "=== [3/3] Verifying objects are deleted ==="
aws "$ENDPOINT" s3 ls s3://$BUCKET/models/ --recursive || true

echo ""
echo "Failure reproduced: model artifact and config are missing."
echo "Application would now fail with NoSuchKey on startup."