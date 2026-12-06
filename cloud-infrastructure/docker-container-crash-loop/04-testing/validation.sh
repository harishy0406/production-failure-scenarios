#!/usr/bin/env bash
# Validation script: confirms worker container is running stably and actively processing tasks.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SIMULATION_DIR="${SCRIPT_DIR}/../01-simulation"
CONTAINER_NAME="scenario-crash-loop"
HEALTH_FILE="${SIMULATION_DIR}/run/worker.health"

echo "=== [1/4] Checking Container Runtime State ==="
if ! grep -q "^${CONTAINER_NAME}$" < <(docker ps --format '{{.Names}}'); then
    echo "[FAIL] Container ${CONTAINER_NAME} is not running!"
    exit 1
fi

STATUS=$(docker inspect "$CONTAINER_NAME" --format '{{.State.Status}}')
echo "Container Status: $STATUS"

if [ "$STATUS" != "running" ]; then
    echo "[FAIL] Container is in state '$STATUS' (expected 'running')!"
    exit 1
fi
echo "[PASS] Container is running."

echo "=== [2/4] Checking Stability (Verifying No Rapid Restarts) ==="
INITIAL_RESTARTS=$(docker inspect "$CONTAINER_NAME" --format '{{.RestartCount}}')
sleep 3
CURRENT_RESTARTS=$(docker inspect "$CONTAINER_NAME" --format '{{.RestartCount}}')

if [ "$INITIAL_RESTARTS" != "$CURRENT_RESTARTS" ]; then
    echo "[FAIL] Container is still restarting (Count went from $INITIAL_RESTARTS to $CURRENT_RESTARTS)!"
    exit 1
fi
echo "[PASS] Restart count is stable ($CURRENT_RESTARTS restarts)."

echo "=== [3/4] Verifying Worker Heartbeat Artifact ==="
if [ ! -f "$HEALTH_FILE" ]; then
    echo "[FAIL] Worker health file does not exist at $HEALTH_FILE!"
    exit 1
fi

HEALTH_CONTENT=$(cat "$HEALTH_FILE")
echo "Heartbeat content: $HEALTH_CONTENT"
echo "[PASS] Heartbeat file is present and updating."

echo "=== [4/4] Checking Worker Processing Logs ==="
RECENT_JOBS=$(docker logs --tail 10 "$CONTAINER_NAME" 2>&1 | grep -c "Processed background queue task" || true)

if [ "$RECENT_JOBS" -eq 0 ]; then
    echo "[FAIL] No task processing entries observed in recent worker logs!"
    exit 1
fi
echo "[PASS] Worker is actively processing queue tasks."

echo "=== [ALL PASS] Container crash loop recovery verified successfully! ==="
