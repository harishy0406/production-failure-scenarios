#!/usr/bin/env python3
"""
Automated PostgreSQL disk-full recovery tool.
Reclaims safe temporary/log files (never touching pg_wal), ensures PostgreSQL is running,
identifies inactive replication slots holding WAL, drops them, and issues CHECKPOINT.
"""

import argparse
import subprocess
import sys
import time


def run_cmd(cmd: list[str], check: bool = True) -> subprocess.CompletedProcess:
    return subprocess.run(cmd, text=True, capture_output=True, check=check)


def is_container_running(container: str) -> bool:
    res = run_cmd(["docker", "ps", "--format", "{{.Names}}"], check=False)
    return container in res.stdout.splitlines()


def wait_for_postgres(container: str, user: str, db: str, timeout: int = 20) -> bool:
    for _ in range(timeout):
        res = run_cmd(
            ["docker", "exec", container, "pg_isready", "-U", user, "-d", db],
            check=False,
        )
        if res.returncode == 0:
            return True
        time.sleep(1)
    return False


def main() -> int:
    parser = argparse.ArgumentParser(description="Recover PostgreSQL from PGDATA/WAL disk exhaustion")
    parser.add_argument("--container", default="scenario-pg-diskfull", help="Docker container name")
    parser.add_argument("--user", default="postgres", help="PostgreSQL superuser")
    parser.add_argument("--db", default="orders_db", help="Target database name")
    parser.add_argument("--dry-run", action="store_true", help="Preview recovery steps without modifying state")
    args = parser.parse_args()

    print(f"[INFO] Inspecting container '{args.container}'...")
    running = is_container_running(args.container)

    if not running:
        print(f"[WARN] Container '{args.container}' is not running.")
        if args.dry_run:
            print(f"[DRY-RUN] Would start container '{args.container}'.")
        else:
            print(f"[ACTION] Starting container '{args.container}'...")
            run_cmd(["docker", "start", args.container])

    if args.dry_run:
        print("[DRY-RUN] Would remove files in /var/lib/postgresql/data/base/pgsql_tmp/ and log/*.log")
        print("[DRY-RUN] Would drop inactive slots in pg_replication_slots and execute CHECKPOINT;")
        return 0

    if not wait_for_postgres(args.container, args.user, args.db):
        print("[ERROR] PostgreSQL did not become ready in time.")
        return 1

    print("[ACTION] Reclaiming safe temp spill and log files (preserving pg_wal)...")
    run_cmd(["docker", "exec", args.container, "sh", "-c", "rm -f /var/lib/postgresql/data/base/pgsql_tmp/*"], check=False)
    run_cmd(["docker", "exec", args.container, "sh", "-c", "rm -f /var/lib/postgresql/data/log/*.log"], check=False)

    print("[INFO] Checking for inactive replication slots pinning WAL...")
    slots_res = run_cmd(
        [
            "docker", "exec", args.container, "psql",
            "-U", args.user, "-d", args.db, "-t", "-A", "-c",
            "SELECT slot_name FROM pg_replication_slots WHERE active = false;",
        ],
        check=False,
    )

    inactive_slots = [s.strip() for s in slots_res.stdout.splitlines() if s.strip()]
    if inactive_slots:
        for slot in inactive_slots:
            print(f"[ACTION] Dropping inactive replication slot: {slot}")
            run_cmd(
                [
                    "docker", "exec", args.container, "psql",
                    "-U", args.user, "-d", args.db, "-c",
                    f"SELECT pg_drop_replication_slot('{slot}');",
                ]
            )
    else:
        print("[INFO] No inactive replication slots found.")

    print("[ACTION] Executing CHECKPOINT to recycle obsolete WAL segments...")
    run_cmd(["docker", "exec", args.container, "psql", "-U", args.user, "-d", args.db, "-c", "CHECKPOINT;"])

    df_res = run_cmd(["docker", "exec", args.container, "df", "-h", "/var/lib/postgresql/data"], check=False)
    print("[INFO] Current PGDATA disk usage:")
    print(df_res.stdout.strip())

    print("[COMPLETED] PostgreSQL disk-full recovery finished.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
