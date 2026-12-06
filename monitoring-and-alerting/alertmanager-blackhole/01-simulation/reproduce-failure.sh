#!/usr/bin/env bash
# Failure Injection: deploys broken routing tree and sends unmatched critical alert.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

CONTAINER_NAME="scenario-alertmanager"

echo "=== [WARNING] Simulating Alertmanager Route Black Hole ==="

if ! grep -q "^${CONTAINER_NAME}$" < <(docker ps --format '{{.Names}}'); then
    echo "Error: Container ${CONTAINER_NAME} is not running. Execute setup.sh first."
    exit 1
fi

echo "Deploying broken alertmanager configuration (dropping unmatched alerts)..."
cp alertmanager_broken.yml alertmanager.yml

echo "Issuing hot reload to Alertmanager..."
curl -s -X POST http://localhost:9093/-/reload

echo "Wiping receiver log to isolate new notifications..."
docker exec scenario-mock-receiver sh -c "> /app/received_alerts.log"

echo "Injecting Critical Service Failure alert (lacking tier=Tier1 label)..."
curl -s -X POST http://localhost:9093/api/v2/alerts \
  -H "Content-Type: application/json" \
  -d '[{
    "labels": {
      "alertname": "CriticalDatabaseCrash",
      "severity": "critical",
      "service": "database"
    },
    "annotations": {
      "summary": "Production database is down"
    }
  }]'

echo "Waiting 4 seconds for route evaluation..."
sleep 4

RECEIVED_COUNT=$(curl -s http://localhost:5001/alerts | grep -c "CriticalDatabaseCrash" || true)
echo "Notifications received by on-call receiver: $RECEIVED_COUNT (Expected: 0)"

if [ "$RECEIVED_COUNT" -eq 0 ]; then
    echo "=== [INCIDENT CONFIRMED] Alert fired in Alertmanager but was dropped by blackhole route! ==="
else
    echo "Unexpected: Alert was received."
fi
