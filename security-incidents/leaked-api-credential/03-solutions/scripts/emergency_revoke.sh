#!/usr/bin/env bash
# Immediate containment script: revokes leaked token in place
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOKENS_FILE="${SCRIPT_DIR}/../../01-simulation/tokens.json"
TARGET_TOKEN="${1:-prod_adm_991823abf10928}"

echo "Executing emergency revocation for token: $TARGET_TOKEN"

if [ ! -f "$TOKENS_FILE" ]; then
    echo "Error: Tokens store not found at $TOKENS_FILE"
    exit 1
fi

python3 -c "
import json
f = '$TOKENS_FILE'
with open(f, 'r') as fp:
    tokens = json.load(fp)
if '$TARGET_TOKEN' in tokens:
    tokens['$TARGET_TOKEN']['status'] = 'revoked'
    with open(f, 'w') as fp:
        json.dump(tokens, fp, indent=2)
    print('Token successfully marked as revoked.')
else:
    print('Token was not found in active store.')
"

echo "Testing revocation against live gateway..."
HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" -H "Authorization: Bearer ${TARGET_TOKEN}" http://localhost:8080/admin/data || true)
echo "HTTP Response code with revoked token: $HTTP_CODE (Expected: 401)"

if [ "$HTTP_CODE" = "401" ]; then
    echo "Revocation confirmed. Token is rejected."
else
    echo "Warning: Gateway returned unexpected code $HTTP_CODE"
    exit 1
fi
