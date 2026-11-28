# Detailed Scenario Narrative: Docker Container Crash Loop

## Context
At 04:30 UTC, an automated cloud node restart occurred due to a kernel patch update. Following the node reboot, Docker Compose restarted all containers defined in the project.

While the primary API and database containers came up cleanly, the background queue worker failed to reach a healthy running state:
```text
CONTAINER ID   IMAGE                 COMMAND                  STATUS                          PORTS
f2e3d4c5b6a7   worker-service:1.2    "/app/entrypoint.sh …"   Restarting (1) 3 seconds ago   
```

Alerts triggered in Alertmanager: `WorkerServiceCrashLooping`. Background tasks, including payment webhook processing and email dispatches, began queuing up in Redis without being consumed.

## Why Stale Locks Crash Containers
Many daemonized applications (such as Rails Puma/Unicorn, PostgreSQL, Apache, and custom Python/Node queue workers) write their operating system process ID into a PID file (e.g. `/app/run/worker.pid`) upon boot.

When the application terminates normally:
1. It deletes `/app/run/worker.pid`.
2. It closes all sockets and exits with status 0.

When the container or host dies abruptly (OOM kill, power loss, `kill -9`, or Docker daemon restart):
1. The process dies before it can execute cleanup routines.
2. The persistent volume retains the old `worker.pid` file on disk.
3. The new container boots, checks for the presence of `worker.pid`, assumes an instance is already running, and aborts with exit code 1.
4. Docker's restart policy immediately re-runs the container, creating an endless restart loop.

## Investigation Path
1. Check the container state and exit code:
   ```bash
   docker inspect scenario-crash-loop --format '{{.State.Status}} (ExitCode: {{.State.ExitCode}})'
   ```
2. Read the startup logs to find the exact termination reason:
   ```bash
   docker logs --tail 20 scenario-crash-loop
   ```
3. Locate and inspect the stale lockfile on the mounted volume.

## Resolution
Remove the stale lockfile from the volume, restart the container, and update the entrypoint script to prevent future occurrences.
