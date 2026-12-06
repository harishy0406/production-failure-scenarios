#!/usr/bin/env bash
# Sandbox Setup: provisions gateway with active production admin token.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "=== [1/3] Initializing Token Store ==="
cat << 'EOF' > tokens.json
{
  "prod_adm_991823abf10928": {
    "owner": "admin_service",
    "scope": "admin",
    "status": "active"
  }
}
EOF

echo "=== [2/3] Starting Gateway Container via Docker Compose ==="
docker compose up -d

echo "=== [3/3] Waiting for Gateway Health Readiness ==="
sleep 3

if ! grep -q "^scenario-auth-gateway$" < <(docker ps --format '{{.Names}}'); then
    echo "Error: Container failed to start."
    exit 1
fi

echo "Testing initial health status..."
curl -s http://localhost:8080/health || true
echo ""
echo "Setup complete. Gateway is online on port 8080 with token prod_adm_991823abf10928."
