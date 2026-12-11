#!/usr/bin/env bash
# Teardown: stops all containers and cleans up volumes.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "=== Stopping all containers and removing volumes ==="
docker compose down -v

echo "=== Cleaning up any remaining kind containers ==="
docker rm -f vm-termination-kind-control vm-termination-kind-worker1 vm-termination-kind-worker2 vm-termination-localstack 2>/dev/null || true

echo "Teardown complete."