#!/usr/bin/env bash
# Validation script: fires a live test alert and confirms delivery to webhook receiver.
set -euo pipefail

ALERTMANAGER_URL="http://localhost:9093"
RECEIVER_URL="http://localhost:5001"

echo "=== [1/4] Checking Container Runtime Health ==="
if ! grep -q "^scenario-alertmanager$" < <(docker ps --format '{{.Names}}'); then
    echo "[FAIL] Alertmanager container is not running!"
    exit 1
fi

if ! grep -q "^scenario-mock-receiver$" < <(docker ps --format '{{.Names}}'); then
    echo "[FAIL] Mock receiver container is not running!"
    exit 1
fi
echo "[PASS] Both containers are running."

echo "=== [2/4] Verifying Alertmanager Readiness ==="
AM_STATUS=$(curl -s -o /dev/null -w "%{http_code}" "${ALERTMANAGER_URL}/-/ready" || true)
if [ "$AM_STATUS" != "200" ]; then
    echo "[FAIL] Alertmanager not ready (HTTP $AM_STATUS)!"
    exit 1
fi
echo "[PASS] Alertmanager is ready."

echo "=== [3/4] Firing Canary Alert (Unmatched Label Set) ==="
CANARY_NAME="ValidationCanary_$(date +%s)"
PAYLOAD="[{
  \"labels\": {
    \"alertname\": \"$CANARY_NAME\",
    \"severity\": \"critical\",
    \"environment\": \"staging\",
    \"service\": \"payment-processor\"
  },
  \"annotations\": {
    \"summary\": \"Canary alert testing catch-all route\"
  }
}]"

POST_STATUS=$(curl -s -o /dev/null -w "%{http_code}" -X POST "${ALERTMANAGER_URL}/api/v2/alerts" \
  -H "Content-Type: application/json" \
  -d "$PAYLOAD" || true)

if [ "$POST_STATUS" != "200" ]; then
    echo "[FAIL] Could not post alert to Alertmanager (HTTP $POST_STATUS)!"
    exit 1
fi
echo "[PASS] Canary alert accepted by Alertmanager."

echo "=== [4/4] Verifying Delivery at Webhook Receiver ==="
echo "Waiting 4 seconds for alert dispatch..."
sleep 4

ALERTS_RECEIVED=$(curl -s "${RECEIVER_URL}/alerts" || true)

if grep -q "$CANARY_NAME" <<< "$ALERTS_RECEIVED"; then
    echo "[PASS] Webhook receiver confirmed receipt of canary notification!"
else
    echo "[FAIL] Canary notification did not reach the receiver!"
    echo "Current receiver log: $ALERTS_RECEIVED"
    exit 1
fi

echo "=== [ALL PASS] Alertmanager notification delivery verified successfully! ==="
