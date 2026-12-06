#!/usr/bin/env bash
# Failure Injection: sends 8MB ingest payloads to exhaust the 64MB cgroup limit and trigger OOM kill.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

CONTAINER_NAME="scenario-oom-worker"

echo "=== [WARNING] Simulating Cgroup OOM Kill ==="

if ! grep -q "^${CONTAINER_NAME}$" < <(docker ps --format '{{.Names}}'); then
    echo "Error: Container ${CONTAINER_NAME} is not running. Run setup.sh first."
    exit 1
fi

for i in $(seq 1 12); do
    echo "Sending 8MB payload batch #$i..."
    if ! curl -sf -X POST http://localhost:8085/ingest \
        -H "Content-Type: application/json" \
        -d '{"mb": 8}' >/dev/null; then
        echo "Connection dropped on batch #$i!"
        break
    fi
    sleep 0.5
done

sleep 2

EXIT_CODE=$(docker inspect "$CONTAINER_NAME" --format '{{.State.ExitCode}}' || echo "unknown")
OOM_KILLED=$(docker inspect "$CONTAINER_NAME" --format '{{.State.OOMKilled}}' || echo "unknown")

echo "Container ExitCode: $EXIT_CODE | OOMKilled: $OOM_KILLED"
if [ "$OOM_KILLED" = "true" ] || [ "$EXIT_CODE" = "137" ]; then
    echo "=== [INCIDENT CONFIRMED] Kernel OOM killer terminated the worker (Exit 137)! ==="
else
    echo "Unexpected state: ExitCode=$EXIT_CODE OOMKilled=$OOM_KILLED"
fi
