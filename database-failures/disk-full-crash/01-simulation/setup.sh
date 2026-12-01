#!/usr/bin/env bash
# Sandbox Setup: provisions PostgreSQL on a 96MB tmpfs mount with an inactive replication slot.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "=== [1/3] Starting PostgreSQL container (96MB tmpfs PGDATA) ==="
docker compose up -d

echo "=== [2/3] Waiting for PostgreSQL to accept connections ==="
READY=0
for _ in $(seq 1 20); do
    if docker exec scenario-pg-diskfull pg_isready -U postgres -d orders_db >/dev/null 2>&1; then
        READY=1
        break
    fi
    sleep 1
done

if [ "$READY" -ne 1 ]; then
    echo "Error: PostgreSQL did not become ready in time."
    exit 1
fi

echo "=== [3/3] Verifying baseline data and replication slot ==="
docker exec scenario-pg-diskfull psql -U postgres -d orders_db -c "SELECT COUNT(*) AS baseline_orders FROM orders;"
docker exec scenario-pg-diskfull psql -U postgres -d orders_db -c "SELECT slot_name, active, restart_lsn FROM pg_replication_slots;"
docker exec scenario-pg-diskfull df -h /var/lib/postgresql/data

echo "Setup complete. PostgreSQL is healthy."
