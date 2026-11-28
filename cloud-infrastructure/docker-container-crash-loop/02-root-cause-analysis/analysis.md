# Root Cause Analysis: Docker Container Crash Loop

## 1. Incident Overview
- **Incident Description:** Worker container fails startup repeatedly with Exit Code 1.
- **Root Cause Classification:** Stale PID lockfile on mounted volume blocking process initialization.

## 2. Forensic Investigation & Evidence

### Step 1: Inspect Container Status and Restart Count
Check the container status and restart count:
```bash
docker inspect scenario-crash-loop --format 'Status: {{.State.Status}} | RestartCount: {{.RestartCount}} | ExitCode: {{.State.ExitCode}}'
```

Sample output:
```text
Status: restarting | RestartCount: 14 | ExitCode: 1
```

### Step 2: Read Container Logs
Check the standard error stream of the failing container:
```bash
docker logs --tail 15 scenario-crash-loop
```

Sample output:
```text
[2026-11-28T04:30:15Z] [ENTRYPOINT] Initializing worker service...
[2026-11-28T04:30:15Z] [ERROR] Stale lockfile detected: /app/run/worker.pid
[2026-11-28T04:30:15Z] [ERROR] Lockfile indicates another worker instance is active (PID: 1042).
[2026-11-28T04:30:15Z] [CRITICAL] Refusing to start duplicate worker. Exiting with status 1.
```

### Step 3: Verify Process Liveness
Check if any active process actually corresponds to the recorded PID. Inside the container or on the host, PID 1042 either does not exist or belongs to an unrelated host process.

Because the container runtime is isolated, no worker process is running. The lockfile is an uncleaned artifact from the previous unexpected shutdown.

## 3. Contributing Factors
1. Container restart policy (`restart: always` or `on-failure`) repeated the failed startup indefinitely.
2. The legacy entrypoint script checked for file existence without verifying process liveness or removing stale locks during boot.
