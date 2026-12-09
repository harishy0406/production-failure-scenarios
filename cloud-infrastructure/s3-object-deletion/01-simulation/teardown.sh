#!/usr/bin/env bash
# Teardown: stops LocalStack and cleans up volumes.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "=== Stopping LocalStack and removing volumes ==="
docker compose down -v

echo "=== Cleaning up temporary files ==="
rm -f /tmp/model.pkl /tmp/config.yaml /tmp/model_v31.pkl /tmp/lifecycle-bad.json /tmp/lifecycle-good.json

echo "Teardown complete."