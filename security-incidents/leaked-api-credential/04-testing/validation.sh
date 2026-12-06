#!/usr/bin/env bash
# Validation script: confirms containment of leaked credential and health of replacement keys.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOKENS_FILE="${SCRIPT_DIR}/../01-simulation/tokens.json"
CONTAINER_NAME="scenario-auth-gateway"
LEAKED_TOKEN="prod_adm_991823abf10928"
GATEWAY_URL="http://localhost:8080/admin/data"

echo "=== [1/4] Checking Gateway Container Health ==="
if ! grep -q "^${CONTAINER_NAME}$" < <(docker ps --format '{{.Names}}'); then
    echo "[FAIL] Container ${CONTAINER_NAME} is not running!"
    exit 1
fi

HEALTH_STATUS=$(curl -s -o /dev/null -w "%{http_code}" http://localhost:8080/health || true)
if [ "$HEALTH_STATUS" != "200" ]; then
    echo "[FAIL] Gateway health check returned status $HEALTH_STATUS!"
    exit 1
fi
echo "[PASS] Gateway is running and healthy."

echo "=== [2/4] Verifying Leaked Token is Rejected (HTTP 401) ==="
LEAKED_CODE=$(curl -s -o /dev/null -w "%{http_code}" -H "Authorization: Bearer ${LEAKED_TOKEN}" "$GATEWAY_URL" || true)
echo "Leaked token response code: $LEAKED_CODE"

if [ "$LEAKED_CODE" != "401" ]; then
    echo "[FAIL] Leaked token is still active (Returned HTTP $LEAKED_CODE)!"
    exit 1
fi
echo "[PASS] Leaked token is rejected with HTTP 401 Unauthorized."

echo "=== [3/4] Verifying Replacement Token Functionality ==="
ACTIVE_TOKEN=$(python3 -c "
import json
with open('$TOKENS_FILE') as f:
    tokens = json.load(f)
active = [k for k, v in tokens.items() if v.get('status') == 'active']
if active:
    print(active[0])
else:
    print('')
")

if [ -z "$ACTIVE_TOKEN" ]; then
    echo "[FAIL] No active replacement token found in $TOKENS_FILE!"
    exit 1
fi

ACTIVE_CODE=$(curl -s -o /dev/null -w "%{http_code}" -H "Authorization: Bearer ${ACTIVE_TOKEN}" "$GATEWAY_URL" || true)
echo "Active replacement token response code: $ACTIVE_CODE"

if [ "$ACTIVE_CODE" != "200" ]; then
    echo "[FAIL] Active replacement token failed (Returned HTTP $ACTIVE_CODE)!"
    exit 1
fi
echo "[PASS] Replacement token functions correctly."

echo "=== [4/4] Verifying Audit Logs for Rejection Records ==="
REJECTIONS=$(docker logs --tail 20 "$CONTAINER_NAME" 2>&1 | grep -c "401 Unauthorized" || true)
if [ "$REJECTIONS" -eq 0 ]; then
    echo "[WARN] No rejection events found in recent buffer, but live calls returned 401."
else
    echo "[PASS] Audit stream accurately records authorization rejection events."
fi

echo "=== [ALL PASS] Credential leakage containment verified successfully! ==="
