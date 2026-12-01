# Validation Test Cases: Disk-Full Database Crash

| Test ID | Description | Expected Result |
|---|---|---|
| `TC-01` | Container runtime & PostgreSQL `pg_isready` | Container is running and accepts TCP connections on 5432 |
| `TC-02` | Inactive replication slot cleanup | `pg_replication_slots` has 0 inactive slots pinning WAL |
| `TC-03` | PGDATA filesystem utilization | Disk usage on `/var/lib/postgresql/data` is below 85% |
| `TC-04` | Write transaction & WAL flush | `INSERT` + `CHECKPOINT` succeeds without `ENOSPC` errors |
