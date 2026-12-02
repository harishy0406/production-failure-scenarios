#!/usr/bin/env bash
# Sandbox Setup: builds and starts the 64MB memory-limited worker container.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "=== [1/2] Building and starting memory-capped worker (64MB limit) ==="
MAX_CACHE_ITEMS=0 docker compose up -d --build

echo "=== [2/2] Waiting for worker /health endpoint ==="
READY=0
for _ in $(seq 1 15); do
    if curl -sf http://localhost:8085/health >/dev/null 2>&1; then
        READY=1
        break
    fi
    sleep 1
done

if [ "$READY" -ne 1 ]; then
    echo "Error: Worker did not become ready."
    exit 1
fi

curl -s http://localhost:8085/health
echo ""
echo "Setup complete. Worker is healthy with 64MB cgroup ceiling."
