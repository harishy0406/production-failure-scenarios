---
title: "Docker Container Crash Loop (Stale Lockfile)"
category: "cloud-infrastructure"
severity: "P1"
technologies: ["Docker", "Docker Compose", "Linux", "Bash", "Python"]
difficulty: "Beginner"
estimated_time: "15m"
status: "Draft"
---

# Scenario: Docker Container Crash Loop (Stale Lockfile)

## 1. Summary
A containerized background worker enters an endless restart crash loop (`Restarting (1) 2 seconds ago`) following an abrupt host reboot or worker termination. A stale PID lockfile (`/app/run/worker.pid`) was left behind on a persistent volume. On subsequent boot attempts, the startup entrypoint detects the lockfile, assumes another instance is already active, and immediately exits with status code 1.

This scenario covers diagnosing container crash loops using `docker ps -a`, `docker inspect`, and `docker logs`, safely removing stale volume lockfiles, writing automated recovery tooling, and implementing self-healing entrypoint trap patterns.

## 2. Metadata
- **Category:** Cloud & Infrastructure
- **Severity:** P1 (Background queue processing stalled)
- **Primary Tech:** Docker, Docker Compose, Linux, Bash, Python
- **Estimated Time:** 15 minutes
- **Status:** Draft

## 3. Quick Start
Run these commands from this scenario directory:

1. **Start the sandbox environment:**
   ```bash
   ./01-simulation/setup.sh
   ```
2. **Trigger the crash loop failure:**
   ```bash
   ./01-simulation/reproduce-failure.sh
   ```
3. **Investigate the root cause:**
   Follow diagnostic steps in `02-root-cause-analysis/analysis.md` using `docker ps`, `docker inspect`, and `docker logs`.
4. **Execute recovery:**
   Follow manual steps in `03-solutions/manual-recovery/runbook.md` or execute the automated recovery tool:
   ```bash
   python3 03-solutions/automated-recovery/recover_container.py
   ```
5. **Validate recovery:**
   ```bash
   ./04-testing/validation.sh
   ```
6. **Teardown the sandbox:**
   ```bash
   ./01-simulation/teardown.sh
   ```

## 4. Incident Impact
- **Blast Radius:** All asynchronous worker jobs processed by this container container are blocked.
- **RTO:** Under 5 minutes once the stale lockfile is identified and removed.
- **RPO:** Zero (job queues remain in Redis / database).

## 5. Recovery Approaches
- **Approach 1 (Manual):** Inspect container logs, verify no active process owns the PID, remove `/app/run/worker.pid` from the mounted volume, and start the container.
- **Approach 2 (Automated):** Run `recover_container.py` to inspect the container exit code, verify the lockfile status, unlink stale locks, and restart the service.

## 6. Prevention
- Add pre-launch lockfile cleanup in container entrypoint scripts (`rm -f /app/run/*.pid`).
- Use signal trapping (`trap 'rm -f $PIDFILE; exit' SIGTERM SIGINT`) to ensure graceful cleanup during stops.
