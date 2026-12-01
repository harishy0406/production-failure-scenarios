# Incident Narrative: Disk-Full Database Crash

## Context

A production PostgreSQL 16 instance serves an order-processing service. A week earlier, an analytics pipeline team created a logical replication slot (`analytics_sync_slot`) for a temporary backfill job. The backfill job was shut down, but nobody dropped the replication slot.

Because PostgreSQL retains every WAL segment required by an active or inactive replication slot, `pg_wal` stopped recycling old 16MB WAL files.

## Incident Timeline

- **14:05 UTC**: A batch import job starts inserting 500,000 order records. WAL generation spikes.
- **14:18 UTC**: `pg_wal` consumes the remaining free blocks on `/var/lib/postgresql/data`. Disk usage hits 100%.
- **14:19 UTC**: A background writer attempts to flush a new WAL segment and receives `ENOSPC` (`No space left on device`).
- **14:19 UTC**: PostgreSQL logs `PANIC: could not write to file "pg_wal/xlogtemp.42": No space left on device` and immediately terminates the postmaster and all client connections.
- **14:20 UTC**: Application pods begin failing health checks with `connection refused` on port 5432.
- **14:22 UTC**: An on-call engineer tries restarting the database container. PostgreSQL attempts crash recovery, tries to allocate space for recovery/checkpointing, hits `ENOSPC` again, and exits immediately in a restart loop.

## Observed Symptoms

1. `psql` and application clients fail with `could not connect to server: Connection refused` or `FATAL: the database system is in recovery mode`.
2. Container logs show repeated `PANIC: could not write to file "pg_wal/..." : No space left on device`.
3. `df -h` inside the data volume shows `100%` utilization (`0` available blocks).
4. Restarting PostgreSQL does not resolve the outage.

## Recovery Goal

Reclaim enough free space on the data volume (without ever deleting files directly inside `pg_wal/`), allow PostgreSQL to start up and complete crash recovery, drop the orphaned replication slot, and run a manual `CHECKPOINT` so PostgreSQL safely recycles old WAL segments.
