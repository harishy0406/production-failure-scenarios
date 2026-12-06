#!/usr/bin/env bash
# Failure injection: abruptly kills the container and leaves a stale lockfile.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

CONTAINER_NAME="scenario-crash-loop"
PID_FILE="${SCRIPT_DIR}/run/worker.pid"

echo "=== [WARNING] Simulating Abrupt Crash and Stale Lock Creation ==="

if ! grep -q "^${CONTAINER_NAME}$" < <(docker ps --format '{{.Names}}'); then
    echo "Error: Container ${CONTAINER_NAME} is not running. Execute setup.sh first."
    exit 1
fi

echo "Killing container with SIGKILL (simulating power cut / OOM kill)..."
docker kill -s 9 "$CONTAINER_NAME" >/dev/null

echo "Writing stale lockfile to persistent volume..."
echo "1042" > "$PID_FILE"

echo "Starting container to trigger restart crash loop..."
docker compose up -d

echo "Waiting for container to attempt initialization..."
sleep 3

echo "Current container state:"
docker inspect "$CONTAINER_NAME" --format 'Status: {{.State.Status}} | ExitCode: {{.State.ExitCode}}'

echo "Recent crash log output:"
docker logs --tail 6 "$CONTAINER_NAME" || true

echo "=== [INCIDENT CONFIRMED] Container is stuck in crash loop. Outage is active. ==="
