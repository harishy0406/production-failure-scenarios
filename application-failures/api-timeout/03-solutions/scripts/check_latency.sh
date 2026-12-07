#!/usr/bin/env bash
# Diagnostic helper: inspects gateway worker pool saturation and upstream latency.
set -euo pipefail

GATEWAY_URL="${1:-http://localhost:8086}"
UPSTREAM_URL="${2:-http://localhost:9001}"

echo "=== [1/2] Gateway Worker & Timeout Status ==="
curl -sf "${GATEWAY_URL}/status" || echo "Gateway unreachable"
echo ""

echo "=== [2/2] Direct Upstream /health & /charge Latency ==="
curl -sf "${UPSTREAM_URL}/health" || echo "Upstream unreachable"
echo ""
curl -s --max-time 5 -o /dev/null -w "Upstream /charge time_total=%{time_total}s (HTTP %{http_code})\n" \
    -X POST "${UPSTREAM_URL}/charge" || true
