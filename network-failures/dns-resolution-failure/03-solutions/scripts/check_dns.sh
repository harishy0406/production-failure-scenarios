#!/usr/bin/env bash
# Diagnostic helper: compares direct IP reachability against CoreDNS resolution.
set -euo pipefail

CLIENT_CONTAINER="${1:-scenario-dns-client}"
DNS_SERVER="${2:-172.28.0.10}"
TARGET_HOST="${3:-api.internal.corp}"
TARGET_IP="${4:-172.28.0.20}"

echo "=== [1/3] Checking CoreDNS container status ==="
docker ps --filter "name=scenario-coredns" --format "table {{.Names}}\t{{.Status}}"

echo "=== [2/3] Testing direct IP HTTP connectivity (${TARGET_IP}) ==="
IP_CODE=$(docker exec "$CLIENT_CONTAINER" curl -s -o /dev/null -w "%{http_code}" "http://${TARGET_IP}" || echo "000")
echo "Direct IP HTTP status: $IP_CODE"

echo "=== [3/3] Querying CoreDNS (${DNS_SERVER}) for ${TARGET_HOST} ==="
docker exec "$CLIENT_CONTAINER" dig +time=2 +tries=1 "@${DNS_SERVER}" "$TARGET_HOST" || true
