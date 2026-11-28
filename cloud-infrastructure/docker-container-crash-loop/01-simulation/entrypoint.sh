#!/usr/bin/env sh
# Flawed entrypoint: fails immediately if a PID file exists from a previous crash.
set -e

PID_FILE="/app/run/worker.pid"

echo "[ENTRYPOINT] Initializing worker service..."

if [ -f "$PID_FILE" ]; then
    RECORDED_PID=$(cat "$PID_FILE" 2>/dev/null || echo "unknown")
    echo "[ERROR] Stale lockfile detected: $PID_FILE"
    echo "[ERROR] Lockfile indicates another worker instance is active (PID: $RECORDED_PID)."
    echo "[CRITICAL] Refusing to start duplicate worker. Exiting with status 1."
    exit 1
fi

exec python -u /app/app.py
