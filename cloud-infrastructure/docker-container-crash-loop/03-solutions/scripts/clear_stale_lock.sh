#!/usr/bin/env bash
# Quick helper to clear stale lockfile and restart worker container
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SIMULATION_DIR="${SCRIPT_DIR}/../../01-simulation"
PID_FILE="${SIMULATION_DIR}/run/worker.pid"
CONTAINER_NAME="scenario-crash-loop"

echo "Checking for stale lockfile at $PID_FILE..."

if [ -f "$PID_FILE" ]; then
    RECORDED_PID=$(cat "$PID_FILE" 2>/dev/null || echo "unknown")
    echo "Found lockfile with PID $RECORDED_PID. Removing..."
    rm -f "$PID_FILE"
    echo "Stale lockfile removed."
else
    echo "No lockfile found on disk."
fi

echo "Restarting container via Docker Compose..."
cd "$SIMULATION_DIR"
docker compose up -d

echo "Monitoring startup logs for 3 seconds..."
sleep 3
docker logs --tail 8 "$CONTAINER_NAME"
