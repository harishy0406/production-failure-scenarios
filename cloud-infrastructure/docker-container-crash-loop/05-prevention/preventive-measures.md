# Preventive Measures: Docker Container Crash Loops

## 1. Implement Self-Healing Entrypoint Scripts
Container entrypoints must assume that ungraceful terminations will occur. Rather than failing unconditionally upon finding a lockfile, the entrypoint should verify process liveness:

```sh
PID_FILE="/app/run/worker.pid"

if [ -f "$PID_FILE" ]; then
    OLD_PID=$(cat "$PID_FILE" 2>/dev/null || true)
    # Check if the process actually exists
    if [ -n "$OLD_PID" ] && kill -0 "$OLD_PID" 2>/dev/null; then
        echo "[ERROR] Active process $OLD_PID is running. Aborting."
        exit 1
    else
        echo "[WARN] Stale lockfile detected. Removing $PID_FILE before startup."
        rm -f "$PID_FILE"
    fi
fi
```

## 2. Signal Trapping for Graceful Termination
Ensure applications trap `SIGTERM` and `SIGINT` signals sent by Docker during `docker stop`:

```python
signal.signal(signal.SIGTERM, cleanup_handler)
signal.signal(signal.SIGINT, cleanup_handler)
```

Allow adequate grace period in `docker-compose.yml`:
```yaml
stop_grace_period: 20s
```

## 3. Avoid Persistent Locks on Shared Volumes Where Possible
- Use in-memory filesystems (`tmpfs: /app/run`) for temporary lock and PID files.
- If a container restarts on a new host, `tmpfs` is wiped automatically, eliminating stale lock issues.
