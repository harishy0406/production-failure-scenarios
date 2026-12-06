#!/usr/bin/env bash
# Safe cleanup helper: reclaims pgsql_tmp and old logs, drops inactive replication slots, and checkpoints.
set -euo pipefail

CONTAINER_NAME="${1:-scenario-pg-diskfull}"
DB_USER="${2:-postgres}"
DB_NAME="${3:-orders_db}"

echo "=== [1/4] Checking container state ==="
if ! grep -q "^${CONTAINER_NAME}$" < <(docker ps --format '{{.Names}}'); then
    echo "Container ${CONTAINER_NAME} is stopped. Attempting to start..."
    docker start "$CONTAINER_NAME"
    sleep 3
fi

echo "=== [2/4] Cleaning safe temporary spill files and text logs (never touching pg_wal) ==="
docker exec "$CONTAINER_NAME" sh -c "rm -f /var/lib/postgresql/data/base/pgsql_tmp/*" || true
docker exec "$CONTAINER_NAME" sh -c "rm -f /var/lib/postgresql/data/log/*.log" || true

echo "=== [3/4] Waiting for PostgreSQL readiness ==="
for _ in $(seq 1 15); do
    if docker exec "$CONTAINER_NAME" pg_isready -U "$DB_USER" -d "$DB_NAME" >/dev/null 2>&1; then
        break
    fi
    sleep 1
done

echo "=== [4/4] Dropping inactive replication slots and running CHECKPOINT ==="
docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -d "$DB_NAME" -c "
SELECT pg_drop_replication_slot(slot_name)
FROM pg_replication_slots
WHERE active = false;
"
docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -d "$DB_NAME" -c "CHECKPOINT;"
docker exec "$CONTAINER_NAME" df -h /var/lib/postgresql/data

echo "[SUCCESS] Safe space reclamation and WAL checkpoint complete."
