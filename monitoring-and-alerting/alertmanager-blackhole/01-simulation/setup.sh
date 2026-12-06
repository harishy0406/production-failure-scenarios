#!/usr/bin/env bash
# Sandbox Setup: provisions Alertmanager and mock webhook receiver in healthy state.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "=== [1/3] Preparing Alertmanager configuration ==="
touch received_alerts.log
chmod 666 received_alerts.log

echo "=== [2/3] Starting containers via Docker Compose ==="
docker compose up -d

echo "=== [3/3] Waiting for Alertmanager and Receiver readiness ==="
sleep 4

if ! grep -q "^scenario-alertmanager$" < <(docker ps --format '{{.Names}}'); then
    echo "Error: Alertmanager container failed to start."
    exit 1
fi

echo "Sending initial test alert to verify notification delivery..."
curl -s -X POST http://localhost:9093/api/v2/alerts \
  -H "Content-Type: application/json" \
  -d '[{
    "labels": {
      "alertname": "TestAlertHealthy",
      "severity": "warning",
      "service": "api"
    },
    "annotations": {
      "summary": "Initial baseline alert"
    }
  }]'

sleep 3
DELIVERED=$(curl -s http://localhost:5001/alerts || true)
echo "Delivered alerts: $DELIVERED"
echo "Setup complete. Alertmanager and receiver are healthy."
