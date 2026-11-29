#!/usr/bin/env bash
# Sandbox Teardown: cleans up simulation container and volumes.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "Stopping simulation gateway container..."
docker compose down --remove-orphans

echo "Teardown complete."
