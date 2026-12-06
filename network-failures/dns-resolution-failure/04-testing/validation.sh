#!/usr/bin/env bash
# Validation script: verifies CoreDNS resolves api.internal.corp to 172.28.0.20 and serves HTTP 200.
set -euo pipefail

DNS_CONTAINER="scenario-coredns"
CLIENT_CONTAINER="scenario-dns-client"
DNS_SERVER="172.28.0.10"
TARGET_HOST="api.internal.corp"
EXPECTED_IP="172.28.0.20"

echo "=== [1/4] Checking Container Runtime Health ==="
for c in "$DNS_CONTAINER" "scenario-dns-api" "$CLIENT_CONTAINER"; do
    if ! docker ps --format '{{.Names}}' | grep -q "^${c}$"; then
        echo "[FAIL] Container ${c} is not running!"
        exit 1
    fi
done
echo "[PASS] All simulation containers are running."

echo "=== [2/4] Verifying DNS A Record Resolution ==="
RESOLVED_IP=$(docker exec "$CLIENT_CONTAINER" dig +short +time=2 +tries=1 "@${DNS_SERVER}" "$TARGET_HOST" | tail -n 1 || true)
if [ "$RESOLVED_IP" != "$EXPECTED_IP" ]; then
    echo "[FAIL] Expected ${EXPECTED_IP}, got '${RESOLVED_IP}'!"
    exit 1
fi
echo "[PASS] ${TARGET_HOST} resolved to ${RESOLVED_IP}."

echo "=== [3/4] Verifying NOERROR DNS Response Status ==="
DIG_STATUS=$(docker exec "$CLIENT_CONTAINER" dig +time=2 +tries=1 "@${DNS_SERVER}" "$TARGET_HOST" | grep -E "status: " || true)
if ! echo "$DIG_STATUS" | grep -q "status: NOERROR"; then
    echo "[FAIL] Unexpected DNS status: ${DIG_STATUS}"
    exit 1
fi
echo "[PASS] DNS response status is NOERROR."

echo "=== [4/4] Verifying End-to-End HTTP Connectivity via Hostname ==="
HTTP_CODE=$(docker exec "$CLIENT_CONTAINER" curl -sf -o /dev/null -w "%{http_code}" "http://${TARGET_HOST}" || echo "000")
if [ "$HTTP_CODE" != "200" ]; then
    echo "[FAIL] HTTP request to http://${TARGET_HOST} returned ${HTTP_CODE}!"
    exit 1
fi
echo "[PASS] HTTP 200 returned via DNS hostname."

echo "=== [ALL PASS] CoreDNS resolution and connectivity verified! ==="
