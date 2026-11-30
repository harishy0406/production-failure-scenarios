#!/usr/bin/env bash
# Quick helper to trigger zero-downtime hot reload on Alertmanager
set -euo pipefail

ALERTMANAGER_URL="${1:-http://localhost:9093}"

echo "Issuing hot reload request to Alertmanager at $ALERTMANAGER_URL/-/reload..."

STATUS_CODE=$(curl -s -o /dev/null -w "%{http_code}" -X POST "${ALERTMANAGER_URL}/-/reload" || true)

if [ "$STATUS_CODE" = "200" ]; then
    echo "[SUCCESS] Configuration reload accepted (HTTP 200)."
else
    echo "[ERROR] Failed to reload configuration (HTTP $STATUS_CODE). Check Alertmanager logs."
    exit 1
fi
