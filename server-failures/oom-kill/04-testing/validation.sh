#!/usr/bin/env bash
# Validation script: verifies bounded cache configuration and sustained load stability without OOM kill.
set -euo pipefail

CONTAINER_NAME="${1:-scenario-oom-worker}"
HEALTH_URL="${2:-http://localhost:8085/health}"
INGEST_URL="${3:-http://localhost:8085/ingest}"

echo "=== [1/4] Checking Container Runtime & Health ==="
if ! grep -q "^${CONTAINER_NAME}$" < <(docker ps --format '{{.Names}}'); then
    echo "[FAIL] Container ${CONTAINER_NAME} is not running!"
    exit 1
fi

HEALTH_JSON=$(curl -sf "$HEALTH_URL" || true)
if [ -z "$HEALTH_JSON" ]; then
    echo "[FAIL] Worker /health endpoint did not respond!"
    exit 1
fi
echo "[PASS] Worker responded: $HEALTH_JSON"

echo "=== [2/4] Verifying Bounded Cache Configuration ==="
if grep -q '"max_cache_items": 0' <<< "$HEALTH_JSON"; then
    echo "[FAIL] MAX_CACHE_ITEMS is still 0 (unbounded)!"
    exit 1
fi
echo "[PASS] Cache eviction cap is active."

echo "=== [3/4] Running Sustained 80MB Ingest Load (Exceeding 64MB Cgroup Ceiling) ==="
for i in $(seq 1 10); do
    if ! curl -sf -X POST "$INGEST_URL" \
        -H "Content-Type: application/json" \
        -d '{"mb": 8}' >/dev/null; then
        echo "[FAIL] Worker died during ingest batch #$i!"
        exit 1
    fi
done
echo "[PASS] All 10x 8MB batches completed without OOM kill."

echo "=== [4/4] Verifying Final Container State ==="
OOM_KILLED=$(docker inspect "$CONTAINER_NAME" --format '{{.State.OOMKilled}}')
if [ "$OOM_KILLED" = "true" ]; then
    echo "[FAIL] Container reported OOMKilled=true!"
    exit 1
fi

docker stats --no-stream --format "table {{.Name}}\t{{.MemUsage}}\t{{.MemPerc}}" "$CONTAINER_NAME"
echo "=== [ALL PASS] OOM-kill recovery and memory stability verified! ==="
