# Out Of Memory (OOM) Kill

| Metadata | Value |
|---|---|
| **Category** | `server-failures` |
| **Severity** | P0 (Critical Outage) |
| **Target Stack** | Linux Kernel (`oom-killer`), cgroups, Docker, Python |
| **Failure Mode** | Cgroup memory limit breach triggering `SIGKILL` (Exit Code 137) |
| **Estimated Recovery Time** | 5-10 minutes |

## Overview

When a containerized or cgroup-confined process allocates more anonymous memory than its configured `memory.max` (or exhausts host RAM), the Linux kernel Out-Of-Memory (OOM) killer steps in and terminates the highest-scoring process with `SIGKILL` (exit code `137`). Unlike an application-level exception, an OOM kill leaves no Python traceback or graceful shutdown hook.

This scenario reproduces a cgroup OOM kill in an isolated 64MB container, inspects the kernel/Docker `OOMKilled` telemetry, restores the service with bounded memory configuration, and sets up preventive memory guardrails.

## Directory Structure

```text
oom-kill/
├── README.md
├── scenario.md
├── 01-simulation/
│   ├── Dockerfile
│   ├── app.py
│   ├── docker-compose.yml
│   ├── setup.sh
│   ├── reproduce-failure.sh
│   └── teardown.sh
├── 02-root-cause-analysis/
│   └── analysis.md
├── 03-solutions/
│   ├── manual-recovery/
│   │   └── runbook.md
│   ├── scripts/
│   │   └── inspect_oom.sh
│   └── automated-recovery/
│       └── recover_oom_service.py
├── 04-testing/
│   ├── test-cases.md
│   └── validation.sh
└── 05-prevention/
    ├── preventive-measures.md
    └── memory-alert-rules.yml
```

## Quick Start

1. Build and start the 64MB memory-capped service:
   ```bash
   cd 01-simulation
   ./setup.sh
   ```
2. Trigger the unbounded memory allocation until cgroup OOM kill occurs:
   ```bash
   ./reproduce-failure.sh
   ```
3. Run the automated recovery tool (dry-run first, then live):
   ```bash
   cd ../03-solutions/automated-recovery
   python3 recover_oom_service.py --dry-run
   python3 recover_oom_service.py
   ```
4. Validate service health and bounded memory behavior:
   ```bash
   cd ../../04-testing
   ./validation.sh
   ```
5. Clean up:
   ```bash
   cd ../01-simulation
   ./teardown.sh
   ```
