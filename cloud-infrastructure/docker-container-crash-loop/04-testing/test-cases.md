# Test Cases: Docker Container Crash Loop

## Acceptance Criteria
Following recovery, the worker service must satisfy these checks before closing the incident:

| Test ID | Objective | Procedure | Expected Result |
|---|---|---|---|
| TC-01 | Container State | `docker inspect scenario-crash-loop` | Status is "running" (not "restarting" or "exited") |
| TC-02 | Exit Code Verification | `docker inspect scenario-crash-loop --format '{{.State.ExitCode}}'` | Exit code is 0 |
| TC-03 | Log Output | `docker logs --tail 15 scenario-crash-loop` | Displays active "Processed background queue task" lines |
| TC-04 | Heartbeat Freshness | Inspect `01-simulation/run/worker.health` | Heartbeat timestamp updated within the last 10 seconds |
| TC-05 | No Stale Lock | Check file existence | Lockfile is owned by active running worker PID |
