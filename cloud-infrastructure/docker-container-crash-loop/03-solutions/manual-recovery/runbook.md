# Manual Recovery Runbook: Stale Lockfile Crash Loop

**Target Service:** Background Worker (`scenario-crash-loop`)  
**Target Volume:** `01-simulation/run/`  
**Required Tools:** `docker`, `rm`

---

## Step 1: Diagnose Crash Logs
Check the latest logs from the restarting container:
```bash
docker logs --tail 20 scenario-crash-loop
```
Confirm the presence of:
```text
[ERROR] Stale lockfile detected: /app/run/worker.pid
[CRITICAL] Refusing to start duplicate worker. Exiting with status 1.
```

---

## Step 2: Confirm Process Liveness
Inspect the PID stored in the lockfile:
```bash
cat 01-simulation/run/worker.pid
```
Verify that no container process is actually running with this ID. Inside the isolated container namespace, the old process is terminated.

---

## Step 3: Remove the Stale Lockfile
Unlink the stale lockfile from the mounted volume on the host:
```bash
rm -f 01-simulation/run/worker.pid
```

---

## Step 4: Restart the Container
Recreate or restart the container:
```bash
cd 01-simulation
docker compose up -d
```

---

## Step 5: Verify Health
Confirm the container remains in running state and resumes job processing:
```bash
# Check container status
docker ps --filter "name=scenario-crash-loop"

# Check worker logs
docker logs --tail 10 scenario-crash-loop
```

Proceed to run `./04-testing/validation.sh` to confirm full recovery.
