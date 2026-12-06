#!/usr/bin/env bash
# Sandbox Setup: clears old run artifacts and boots container into healthy state.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

RUN_DIR="${SCRIPT_DIR}/run"
mkdir -p "$RUN_DIR"
rm -f "${RUN_DIR}/worker.pid" "${RUN_DIR}/worker.health"

echo "=== [1/2] Starting container via Docker Compose ==="
docker compose up -d

echo "=== [2/2] Waiting for worker startup ==="
sleep 3

if ! grep -q "^scenario-crash-loop$" < <(docker ps --format '{{.Names}}'); then
    echo "Error: Container failed to start."
    exit 1
fi

echo "Worker container is running healthy."
docker logs --tail 5 scenario-crash-loop
