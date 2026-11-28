#!/usr/bin/env sh
# Production-ready entrypoint pattern with stale lock verification and signal handling.
set -e

PID_FILE="/app/run/worker.pid"

cleanup() {
    echo "[ENTRYPOINT] Received termination signal. Cleaning up lockfile..."
    rm -f "$PID_FILE"
    exit 0
}

trap cleanup TERM INT

if [ -f "$PID_FILE" ]; then
    OLD_PID=$(cat "$PID_FILE" 2>/dev/null || true)

    if [ -n "$OLD_PID" ] && kill -0 "$OLD_PID" 2>/dev/null; then
        echo "[ERROR] Active process with PID $OLD_PID is already running."
        exit 1
    else
        echo "[WARN] Stale lockfile detected from dead process ($OLD_PID). Unlinking..."
        rm -f "$PID_FILE"
    fi
fi

exec "$@"
