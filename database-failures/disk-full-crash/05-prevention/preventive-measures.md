# Preventive Measures: Avoiding PostgreSQL Disk-Full Crashes

## 1. Bound Replication Slot WAL Retention (`max_slot_wal_keep_size`)

Starting with PostgreSQL 13, `max_slot_wal_keep_size` places a hard cap on how much WAL a disconnected replication slot can retain before PostgreSQL invalidates the slot and recycles the segments:

```ini
# postgresql.conf
max_slot_wal_keep_size = 10GB
```

Setting this prevents an abandoned analytics job or dead replica from taking down the primary database.

## 2. Separate `pg_wal` onto a Dedicated Volume

Mount `$PGDATA/pg_wal` on its own dedicated block device or partition. Even if WAL fills up, separating it from `base/` and `log/` makes storage expansion cleaner and prevents noisy application logs from starving WAL writes.

## 3. Keep Emergency Disk Headroom

- Configure ext4 reserved blocks (`tune2fs -m 5`) or keep a pre-allocated dummy/ballast file (e.g., 2-5 GB) on production database volumes that can be deleted instantly during an emergency to give PostgreSQL room to start and complete crash recovery.
- Cap temporary spill files per session using `temp_file_limit` in `postgresql.conf`:

```ini
temp_file_limit = 2GB
```

## 4. Proactive Alerting on WAL & Slot Lag

Deploy Prometheus `postgres_exporter` alerts (see `wal-monitoring-rules.yml`) to page on-call engineers when:
- `PGDATA` disk utilization crosses 75% (warning) and 85% (critical).
- Any replication slot stays inactive for more than 30 minutes or retains excessive WAL bytes.
- `pg_stat_archiver.failed_count` increases (indicating a broken `archive_command`).
