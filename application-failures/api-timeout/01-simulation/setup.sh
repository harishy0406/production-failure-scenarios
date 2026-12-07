#!/usr/bin/env bash
# Sandbox Setup: builds and starts upstream-payment and checkout-gateway in healthy baseline mode.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "=== [1/3] Starting upstream and gateway containers ==="
UPSTREAM_TIMEOUT_SEC=0 CIRCUIT_BREAKER_ENABLED=false docker compose up -d --build

echo "=== [2/3] Waiting for services to become ready ==="
READY=0
for _ in $(seq 1 15); do
    if curl -sf http://localhost:9001/health >/dev/null 2>&1 && curl -sf http://localhost:8086/health >/dev/null 2>&1; then
        READY=1
        break
    fi
    sleep 1
done

if [ "$READY" -ne 1 ]; then
    echo "Error: Services did not become ready in time."
    exit 1
fi

echo "=== [3/3] Testing baseline checkout request ==="
curl -sf -X POST http://localhost:8086/checkout
echo ""
echo "Setup complete. Gateway and upstream are healthy."
