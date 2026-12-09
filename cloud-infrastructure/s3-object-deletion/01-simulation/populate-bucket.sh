#!/usr/bin/env bash
# Populate bucket with test objects simulating ML model artifacts.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

ENDPOINT="--endpoint-url=http://localhost:4566"
BUCKET="ml-artifacts-prod"

echo "=== Creating test model artifacts ==="

# Create a dummy model file
cat > /tmp/model.pkl << 'EOF'
# This is a simulated ML model pickle file
# In reality this would be a serialized scikit-learn / PyTorch / TensorFlow model
model_version: "v3.2"
training_date: "2024-01-10"
accuracy: 0.94
features: ["user_id", "item_id", "timestamp", "context"]
hyperparameters:
  learning_rate: 0.001
  batch_size: 256
  epochs: 50
EOF

# Create a config file
cat > /tmp/config.yaml << 'EOF'
model:
  name: "recommendation-engine"
  version: "v3.2"
  s3_path: "models/v3.2/model.pkl"
inference:
  batch_size: 64
  timeout_ms: 500
EOF

echo "Uploading model artifact..."
aws "$ENDPOINT" s3 cp /tmp/model.pkl s3://$BUCKET/models/v3.2/model.pkl

echo "Uploading config..."
aws "$ENDPOINT" s3 cp /tmp/config.yaml s3://$BUCKET/models/v3.2/config.yaml

echo "Uploading previous version (v3.1)..."
cat > /tmp/model_v31.pkl << 'EOF'
model_version: "v3.1"
training_date: "2023-12-01"
accuracy: 0.91
EOF
aws "$ENDPOINT" s3 cp /tmp/model_v31.pkl s3://$BUCKET/models/v3.1/model.pkl

echo "Verifying objects..."
aws "$ENDPOINT" s3 ls s3://$BUCKET/models/ --recursive

echo "Bucket populated successfully."