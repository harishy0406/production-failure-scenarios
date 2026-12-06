#!/usr/bin/env bash
# Validation script: confirms PostgreSQL health, cleared replication slots, disk headroom, and write capability.
set -euo pipefail

CONTAINER_NAME="${1:-scenario-pg-diskfull}"
DB_USER="${2:-postgres}"
DB_NAME="${3:-orders_db}"

echo "=== [1/4] Checking Container & PostgreSQL Readiness ==="
if ! grep -q "^${CONTAINER_NAME}$" < <(docker ps --format '{{.Names}}'); then
    echo "[FAIL] Container ${CONTAINER_NAME} is not running!"
    exit 1
fi

if ! docker exec "$CONTAINER_NAME" pg_isready -U "$DB_USER" -d "$DB_NAME" >/dev/null 2>&1; then
    echo "[FAIL] PostgreSQL is not accepting connections!"
    exit 1
fi
echo "[PASS] PostgreSQL is up and accepting connections."

echo "=== [2/4] Verifying No Inactive Replication Slots Remain ==="
INACTIVE_SLOTS=$(docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -d "$DB_NAME" -t -A -c \
    "SELECT COUNT(*) FROM pg_replication_slots WHERE active = false;")

if [ "$INACTIVE_SLOTS" -ne 0 ]; then
    echo "[FAIL] Found ${INACTIVE_SLOTS} inactive replication slot(s) still pinning WAL!"
    exit 1
fi
echo "[PASS] Zero inactive replication slots found."

echo "=== [3/4] Checking PGDATA Disk Utilization ==="
USED_PCT=$(docker exec "$CONTAINER_NAME" df -P /var/lib/postgresql/data | awk 'NR==2 {gsub(/%/, "", $5); print $5}')
echo "Current PGDATA usage: ${USED_PCT}%"

if [ "$USED_PCT" -ge 85 ]; then
    echo "[FAIL] PGDATA utilization is too high (${USED_PCT}% >= 85%)!"
    exit 1
fi
echo "[PASS] PGDATA disk headroom is healthy (${USED_PCT}%)."

echo "=== [4/4] Testing Live Write Transaction ==="
docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -d "$DB_NAME" -c \
    "INSERT INTO orders (customer_id, amount, payload) VALUES (999, 12.34, 'validation-canary');" >/dev/null
docker exec "$CONTAINER_NAME" psql -U "$DB_USER" -d "$DB_NAME" -c \
    "DELETE FROM orders WHERE payload = 'validation-canary';" >/dev/null
echo "[PASS] Write transaction committed cleanly."

echo "=== [ALL PASS] PostgreSQL disk-full recovery verified! ==="
