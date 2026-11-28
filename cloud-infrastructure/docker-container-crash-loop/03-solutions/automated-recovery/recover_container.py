#!/usr/bin/env python3
"""
Automated recovery tool for Docker container stale lock crash loops.
Inspects container state, unlinks stale lockfiles, and restarts the service.
Supports dry-run mode.
"""

import argparse
import os
import subprocess
import sys
import time


def get_container_status(container: str) -> tuple[str, int]:
    """Returns (status, exit_code) for the target container."""
    cmd = ["docker", "inspect", container, "--format", "{{.State.Status}}|{{.State.ExitCode}}"]
    res = subprocess.run(cmd, capture_output=True, text=True)
    if res.returncode != 0:
        return "not_found", 1
    parts = res.stdout.strip().split("|")
    return parts[0], int(parts[1])


def remove_stale_lock(pid_file: str, dry_run: bool = False) -> bool:
    if not os.path.exists(pid_file):
        print(f"[INFO] No lockfile found at {pid_file}.")
        return True

    print(f"[RECOVER] Stale lockfile detected: {pid_file}")
    if dry_run:
        print(f"[DRY-RUN] Would remove stale lockfile: {pid_file}")
        return True

    try:
        os.remove(pid_file)
        print("[SUCCESS] Stale lockfile removed.")
        return True
    except OSError as e:
        print(f"[ERROR] Failed to remove lockfile: {e}")
        return False


def restart_service(simulation_dir: str, dry_run: bool = False) -> bool:
    if dry_run:
        print("[DRY-RUN] Would run 'docker compose up -d'.")
        return True

    print("Restarting service via Docker Compose...")
    cmd = ["docker", "compose", "up", "-d"]
    res = subprocess.run(cmd, cwd=simulation_dir, capture_output=True, text=True)
    if res.returncode != 0:
        print(f"[ERROR] Docker compose failed: {res.stderr}")
        return False
    return True


def verify_recovery(container: str, wait_seconds: int = 5) -> bool:
    print(f"Verifying container '{container}' remains running for {wait_seconds} seconds...")
    time.sleep(wait_seconds)

    status, exit_code = get_container_status(container)
    print(f"Container status: {status} (ExitCode: {exit_code})")

    if status == "running" and exit_code == 0:
        print("[PASS] Container is running stably.")
        return True
    else:
        print(f"[FAIL] Container failed to maintain running state (Status: {status})")
        return False


def main():
    parser = argparse.ArgumentParser(description="Automated Recovery for Stale Lock Crash Loops")
    parser.add_argument("--container", default="scenario-crash-loop", help="Target container name")
    parser.add_argument("--pid-file", default="01-simulation/run/worker.pid", help="Path to PID lockfile")
    parser.add_argument("--simulation-dir", default="01-simulation", help="Path to simulation directory")
    parser.add_argument("--dry-run", action="store_true", help="Preview recovery actions without executing")

    args = parser.parse_args()

    status, exit_code = get_container_status(args.container)
    print(f"Current container '{args.container}' status: {status} (ExitCode: {exit_code})")

    if not remove_stale_lock(args.pid_file, dry_run=args.dry_run):
        sys.exit(1)

    if not restart_service(args.simulation_dir, dry_run=args.dry_run):
        sys.exit(1)

    if not args.dry_run:
        if not verify_recovery(args.container):
            sys.exit(1)

    print("[SUCCESS] Automated container crash loop recovery complete.")
    sys.exit(0)


if __name__ == "__main__":
    main()
