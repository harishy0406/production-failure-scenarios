#!/usr/bin/env bash
# Sandbox Teardown: stops simulation containers and cleans up logs.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "Tearing down Alertmanager simulation..."
docker compose down --remove-orphans

if [ -f received_alerts.log ]; then
    rm -f received_alerts.log
fi

echo "Teardown complete."
