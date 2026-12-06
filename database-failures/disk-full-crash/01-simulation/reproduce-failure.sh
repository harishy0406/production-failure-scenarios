#!/usr/bin/env bash
# Failure Injection: fills PGDATA with unrecycled WAL segments and temp spill data until ENOSPC PANIC.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

CONTAINER_NAME="scenario-pg-diskfull"

echo "=== [WARNING] Simulating PostgreSQL Disk-Full Crash ==="

if ! grep -q "^${CONTAINER_NAME}$" < <(docker ps --format '{{.Names}}'); then
    echo "Error: Container ${CONTAINER_NAME} is not running. Run setup.sh first."
    exit 1
fi

echo "Generating uncleaned temp spill and log files in PGDATA..."
docker exec "$CONTAINER_NAME" sh -c "mkdir -p /var/lib/postgresql/data/base/pgsql_tmp && dd if=/dev/zero of=/var/lib/postgresql/data/base/pgsql_tmp/pgsql_tmp_spill.dat bs=1M count=24 2>/dev/null || true"

echo "Running heavy write batch with WAL switches (pinned by analytics_sync_slot)..."
docker exec "$CONTAINER_NAME" psql -U postgres -d orders_db -c "
DO \$\$
BEGIN
    FOR i IN 1..40 LOOP
        INSERT INTO orders (customer_id, amount, payload)
        SELECT (g % 100) + 1, 99.95, REPEAT('burst-order-payload-', 40)
        FROM generate_series(1, 1500) AS g;
        PERFORM pg_switch_wal();
    END LOOP;
END \$\$;
" || true

sleep 2

if ! grep -q "^${CONTAINER_NAME}$" < <(docker ps --format '{{.Names}}'); then
    echo "=== [INCIDENT CONFIRMED] PostgreSQL container crashed due to disk exhaustion! ==="
    docker logs --tail 20 "$CONTAINER_NAME" || true
else
    echo "Container still up; checking disk usage and logs:"
    docker exec "$CONTAINER_NAME" df -h /var/lib/postgresql/data || true
    docker logs --tail 15 "$CONTAINER_NAME" || true
fi
