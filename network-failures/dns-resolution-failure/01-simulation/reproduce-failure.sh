#!/usr/bin/env bash
# Failure Injection: replaces Corefile with broken self-forwarding config and restarts CoreDNS.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "=== [WARNING] Simulating CoreDNS Resolution Failure ==="

if ! grep -q "^scenario-coredns$" < <(docker ps --format '{{.Names}}'); then
    echo "Error: scenario-coredns is not running. Run setup.sh first."
    exit 1
fi

echo "Deploying broken Corefile (missing internal.corp zone + 127.0.0.1:53 loop)..."
cp coredns/Corefile.broken coredns/Corefile

echo "Restarting CoreDNS to apply broken configuration..."
docker restart scenario-coredns >/dev/null
sleep 3

echo "Testing DNS resolution for api.internal.corp..."
if docker exec scenario-dns-client curl -sf --max-time 3 http://api.internal.corp >/dev/null 2>&1; then
    echo "Unexpected: api.internal.corp still resolved."
else
    echo "=== [INCIDENT CONFIRMED] Client failed to resolve api.internal.corp! ==="
fi

echo "Checking direct IP connectivity to 172.28.0.20 (confirming backend is healthy)..."
docker exec scenario-dns-client curl -sf -o /dev/null -w "Direct IP HTTP %{http_code}\n" http://172.28.0.20 || true
