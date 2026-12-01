# Manual Recovery Runbook: PostgreSQL Disk-Full Crash

## Prerequisites

- Shell access to the database host or container runtime (`docker`).
- Superuser access to PostgreSQL (`postgres`).

## Golden Rule

**Never delete files inside `$PGDATA/pg_wal/` manually.** Deleting WAL segments breaks crash recovery and can corrupt the database.

---

## Step 1: Confirm Disk Exhaustion and Identify Safe Cleanup Targets

Check disk usage on the `PGDATA` mount and inspect subdirectories:

```bash
docker exec scenario-pg-diskfull df -h /var/lib/postgresql/data
docker exec scenario-pg-diskfull du -sh /var/lib/postgresql/data/*
```

Look for safe space to reclaim outside `pg_wal/` and `base/[0-9]*`:
- `log/` (rotated PostgreSQL text logs)
- `base/pgsql_tmp/` (temporary sort/hash spill files left behind by crashed queries)

## Step 2: Reclaim Safe Headroom Before Restarting

Remove temporary spill files and old server logs (never touch `pg_wal/` or `pg_xact/`):

```bash
docker exec scenario-pg-diskfull sh -c "rm -f /var/lib/postgresql/data/base/pgsql_tmp/*"
docker exec scenario-pg-diskfull sh -c "rm -f /var/lib/postgresql/data/log/*.log"
```

If `PGDATA` is still at 100% and no safe files remain to delete, expand the underlying EBS/LVM volume or temporarily move `pg_wal/` to a larger disk with a symlink until PostgreSQL completes startup.

## Step 3: Start PostgreSQL and Allow Crash Recovery

If the container or service stopped due to `PANIC`:

```bash
docker start scenario-pg-diskfull
```

Monitor logs until PostgreSQL finishes replaying WAL and reports `database system is ready to accept connections`:

```bash
docker logs -f scenario-pg-diskfull
```

## Step 4: Identify and Drop Stale Replication Slots

Check which replication slots are pinning WAL retention:

```sql
SELECT slot_name,
       plugin,
       slot_type,
       active,
       pg_size_pretty(pg_wal_lsn_diff(pg_current_wal_lsn(), restart_lsn)) AS retained_wal
FROM pg_replication_slots;
```

Confirm with the owning team that an inactive slot (such as `analytics_sync_slot`) is no longer needed, then drop it:

```sql
SELECT pg_drop_replication_slot('analytics_sync_slot');
```

## Step 5: Force a Checkpoint to Recycle WAL

Trigger a manual checkpoint so PostgreSQL releases and recycles obsolete WAL segments:

```sql
CHECKPOINT;
```

Verify disk utilization has dropped back to healthy levels:

```bash
docker exec scenario-pg-diskfull df -h /var/lib/postgresql/data
```
