# Root Cause Analysis: PostgreSQL Disk-Full Crash

## 1. Failure Mechanism

PostgreSQL relies on Write-Ahead Logging (WAL) for ACID durability. Before any data page is modified in memory or flushed to disk, the change must be written sequentially to a WAL segment in `$PGDATA/pg_wal/`.

When the underlying filesystem has zero free space (`ENOSPC`):
1. A backend process or WAL writer fails to write or extend a WAL file.
2. Because PostgreSQL cannot guarantee transaction durability without WAL, it treats any WAL write failure as a fatal condition and raises a `PANIC`.
3. The postmaster terminates all child processes and shuts down cleanly/abruptly without completing a shutdown checkpoint.

## 2. Why `pg_wal` Kept Growing

Under normal operation, PostgreSQL recycles or removes WAL segments older than the last `CHECKPOINT` (bounded by `max_wal_size`). However, WAL retention is pinned if any of the following exist:
- **Stale Replication Slots**: `pg_replication_slots` tracks `restart_lsn` for every slot. Even if a consumer disconnects for days, PostgreSQL will never delete WAL segments newer than `restart_lsn`.
- **Failing `archive_command`**: If `archive_mode = on` and the archive script returns a non-zero exit code, PostgreSQL queues `.ready` files in `pg_wal/archive_status/` and refuses to delete unarchived WAL segments.
- **Uncontrolled `pgsql_tmp` / Unlogged bloat**: Large hash joins or sorts spill temporary files into `base/pgsql_tmp/`, eating remaining disk headroom alongside WAL.

## 3. Forensic Evidence

Typical PostgreSQL error output during this failure:

```text
2026-12-01 14:19:02.411 UTC [42] PANIC:  could not write to file "pg_wal/xlogtemp.42": No space left on device
2026-12-01 14:19:02.412 UTC [1] LOG:  server process (PID 42) was terminated by signal 6: Aborted
2026-12-01 14:19:02.412 UTC [1] LOG:  terminating any other active server processes
2026-12-01 14:19:02.415 UTC [1] LOG:  database system is shut down
```

Inspecting the data directory on disk reveals:
```bash
$ df -h /var/lib/postgresql/data
Filesystem      Size  Used Avail Use% Mounted on
tmpfs            96M   96M     0 100% /var/lib/postgresql/data

$ du -sh /var/lib/postgresql/data/*
32M     /var/lib/postgresql/data/base
64M     /var/lib/postgresql/data/pg_wal
```

## 4. Why Deleting `pg_wal` Files Manually is Dangerous

A common panic-driven mistake during an outage is running `rm -rf pg_wal/*` or deleting old-looking WAL segments by hand. Doing this breaks the WAL timeline required for crash recovery. On next startup, PostgreSQL will fail with:

```text
FATAL:  could not locate required checkpoint record
HINT:  If you are restoring from a backup, touch ".../recovery.signal" ...
```

If you manually delete uncheckpointed WAL segments, the database enters an inconsistent state and requires restoring from backup or running `pg_resetwal` (which risks silent data corruption).

## 5. Safe Remediation Path

1. **Free safe space first** (logs in `log/`, temporary files in `base/pgsql_tmp/`, or non-essential staging files on the same mount; or expand the block volume).
2. **Start PostgreSQL** so it can replay the intact WAL and finish crash recovery.
3. **Inspect `pg_replication_slots`** and drop any inactive/abandoned slots holding back `restart_lsn`.
4. **Execute `CHECKPOINT;`** so PostgreSQL naturally recycles or removes obsolete WAL segments.
