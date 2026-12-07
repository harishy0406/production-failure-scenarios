#!/usr/bin/env bash
# Failure Injection: slows upstream to 12s and fires concurrent requests to exhaust gateway workers.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "=== [WARNING] Simulating Upstream Dependency Timeout & Pool Saturation ==="

if ! grep -q "^scenario-api-gateway$" < <(docker ps --format '{{.Names}}'); then
    echo "Error: scenario-api-gateway is not running. Run setup.sh first."
    exit 1
fi

echo "Injecting 12.0s latency into upstream payment API..."
curl -sf -X POST http://localhost:9001/admin/delay \
    -H "Content-Type: application/json" \
    -d '{"delay_sec": 12.0}' >/dev/null

echo "Launching 4 slow concurrent /checkout requests to pin all 4 gateway workers..."
for _ in $(seq 1 4); do
    curl -s --max-time 15 -X POST http://localhost:8086/checkout >/dev/null 2>&1 &
done

sleep 1

echo "Checking gateway worker status and sending 5th request..."
curl -s http://localhost:8086/status
echo ""
FIFTH_CODE=$(curl -s -o /dev/null -w "%{http_code}" -X POST http://localhost:8086/checkout || echo "000")
echo "5th concurrent /checkout returned HTTP: $FIFTH_CODE (Expected: 503 Worker Pool Exhausted)"

wait || true
