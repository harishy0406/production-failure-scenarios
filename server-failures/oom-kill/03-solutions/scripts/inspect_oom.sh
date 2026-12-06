#!/usr/bin/env bash
# Diagnostic helper: inspects Docker OOMKilled status, exit code, and current memory stats.
set -euo pipefail

CONTAINER_NAME="${1:-scenario-oom-worker}"

echo "=== Inspecting OOM Telemetry for ${CONTAINER_NAME} ==="
if ! docker inspect "$CONTAINER_NAME" >/dev/null 2>&1; then
    echo "Error: Container ${CONTAINER_NAME} does not exist."
    exit 1
fi

docker inspect "$CONTAINER_NAME" --format \
    'Status={{.State.Status}} ExitCode={{.State.ExitCode}} OOMKilled={{.State.OOMKilled}} FinishedAt={{.State.FinishedAt}}'

if grep -q "^${CONTAINER_NAME}$" < <(docker ps --format '{{.Names}}'); then
    echo "=== Live Cgroup Memory Usage ==="
    docker stats --no-stream --format "table {{.Name}}\t{{.MemUsage}}\t{{.MemPerc}}" "$CONTAINER_NAME"
fi
