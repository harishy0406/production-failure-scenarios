#!/usr/bin/env bash
# Sandbox Setup: starts CoreDNS, internal nginx API, and diagnostic client container.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "=== [1/3] Ensuring healthy Corefile is active ==="
cp coredns/Corefile.healthy coredns/Corefile

echo "=== [2/3] Starting containers via Docker Compose ==="
docker compose up -d

echo "=== [3/3] Waiting for diagnostic tools in client container ==="
READY=0
for _ in $(seq 1 20); do
    if docker exec scenario-dns-client which dig >/dev/null 2>&1; then
        READY=1
        break
    fi
    sleep 1
done

if [ "$READY" -ne 1 ]; then
    echo "Error: Client container tools did not install in time."
    exit 1
fi

echo "Verifying baseline DNS resolution and HTTP reachability..."
docker exec scenario-dns-client dig +short @172.28.0.10 api.internal.corp
docker exec scenario-dns-client curl -sf -o /dev/null -w "HTTP %{http_code}\n" http://api.internal.corp

echo "Setup complete. DNS resolution is healthy."
