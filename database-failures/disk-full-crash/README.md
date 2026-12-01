# Disk-Full Database Crash

| Metadata | Value |
|---|---|
| **Category** | `database-failures` |
| **Severity** | P0 (Critical Outage) |
| **Target Stack** | PostgreSQL 16, Linux (`tmpfs` / Storage Volume), Docker |
| **Failure Mode** | `pg_wal` saturation causing `ENOSPC` and PostgreSQL `PANIC` shutdown |
| **Estimated Recovery Time** | 10-15 minutes |

## Overview

When the filesystem backing PostgreSQL's `PGDATA` or `pg_wal` directory hits 100% capacity, PostgreSQL can no longer flush Write-Ahead Log (WAL) segments or write checkpoint records. The database engine immediately triggers a `PANIC` and aborts all backend processes to protect data integrity.

This scenario reproduces a PostgreSQL crash caused by unbounded WAL growth (triggered by an inactive replication slot combined with heavy write traffic) on a size-constrained filesystem, and walks through safe recovery without corrupting the WAL chain.

## Directory Structure

```text
disk-full-crash/
├── README.md
├── scenario.md
├── 01-simulation/
│   ├── docker-compose.yml
│   ├── init.sql
│   ├── setup.sh
│   ├── reproduce-failure.sh
│   └── teardown.sh
├── 02-root-cause-analysis/
│   └── analysis.md
├── 03-solutions/
│   ├── manual-recovery/
│   │   └── runbook.md
│   ├── scripts/
│   │   └── free_wal_space.sh
│   └── automated-recovery/
│       └── recover_postgres_disk.py
├── 04-testing/
│   ├── test-cases.md
│   └── validation.sh
└── 05-prevention/
    ├── preventive-measures.md
    └── wal-monitoring-rules.yml
```

## Quick Start

1. Start the sandboxed PostgreSQL container (uses an isolated 96MB `tmpfs` mount so your host disk is untouched):
   ```bash
   cd 01-simulation
   ./setup.sh
   ```
2. Trigger the disk-full crash:
   ```bash
   ./reproduce-failure.sh
   ```
3. Inspect the failure logs and run automated recovery:
   ```bash
   cd ../03-solutions/automated-recovery
   python3 recover_postgres_disk.py --dry-run
   python3 recover_postgres_disk.py
   ```
4. Validate database health and write capability:
   ```bash
   cd ../../04-testing
   ./validation.sh
   ```
5. Clean up the environment:
   ```bash
   cd ../01-simulation
   ./teardown.sh
   ```
