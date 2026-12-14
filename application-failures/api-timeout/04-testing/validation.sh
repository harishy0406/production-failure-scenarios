#!/usr/bin/env bash
# Validation script: verifies bounded upstream timeouts, fast-fail behavior, and healthy checkout.
set -euo pipefail

GATEWAY_URL="${1:-http://localhost:8086}"
UPSTREAM_URL="${2:-http://localhost:9001}"

echo "=== [1/4] Checking Container Runtime Health ==="
for c in "scenario-api-upstream" "scenario-api-gateway"; do
    if ! grep -q "^${c}$" < <(docker ps --format '{{.Names}}'); then
        echo "[FAIL] Container ${c} is not running!"
        exit 1
    fi
done
echo "[PASS] Both simulation containers are running."

if ! curl -sf "${GATEWAY_URL}/health" >/dev/null; then
    echo "[FAIL] Gateway /health endpoint did not return HTTP 200!"
    exit 1
fi
echo "[PASS] Gateway /health is responding."

echo "=== [2/4] Verifying Bounded Timeout & Circuit Breaker Config ==="
STATUS_JSON=$(curl -sf "${GATEWAY_URL}/status" || true)
if [ -z "$STATUS_JSON" ]; then
    echo "[FAIL] Gateway /status endpoint is unreachable!"
    exit 1
fi
echo "Gateway status: $STATUS_JSON"

if grep -q '"upstream_timeout_sec": 0' <<< "$STATUS_JSON"; then
    echo "[FAIL] UPSTREAM_TIMEOUT_SEC is still unbounded (0)!"
    exit 1
fi
if grep -q '"circuit_state": "disabled"' <<< "$STATUS_JSON"; then
    echo "[FAIL] Circuit breaker is still disabled!"
    exit 1
fi
echo "[PASS] Timeout and circuit breaker settings are active."

echo "=== [3/4] Testing Bounded Failure Under Degraded Upstream (6s Delay) ==="
curl -sf -X POST "${UPSTREAM_URL}/admin/delay" \
    -H "Content-Type: application/json" \
    -d '{"delay_sec": 6.0}' >/dev/null

DEGRADED_CODE=$(curl -s --max-time 4 -o /dev/null -w "%{http_code}" -X POST "${GATEWAY_URL}/checkout" || echo "000")
if [ "$DEGRADED_CODE" != "504" ] && [ "$DEGRADED_CODE" != "503" ]; then
    echo "[FAIL] Expected fast 504/503 under upstream delay, got HTTP ${DEGRADED_CODE}!"
    exit 1
fi
echo "[PASS] Gateway failed fast with HTTP ${DEGRADED_CODE} without hanging."

echo "=== [4/4] Restoring Upstream & Verifying Healthy Checkout ==="
curl -sf -X POST "${UPSTREAM_URL}/admin/delay" \
    -H "Content-Type: application/json" \
    -d '{"delay_sec": 0.05}' >/dev/null

OK_CODE=$(curl -s -o /dev/null -w "%{http_code}" -X POST "${GATEWAY_URL}/checkout" || echo "000")
if [ "$OK_CODE" != "200" ]; then
    echo "[FAIL] Expected HTTP 200 after upstream recovery, got ${OK_CODE}!"
    exit 1
fi
echo "[PASS] Checkout returned HTTP 200."

echo "=== [ALL PASS] Upstream timeout resilience verified! ==="
