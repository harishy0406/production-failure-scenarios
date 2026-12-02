#!/usr/bin/env python3
"""
Automated OOM-kill recovery tool.
Inspects container OOMKilled/exit-137 state, redeploys with a bounded MAX_CACHE_ITEMS cap,
and verifies /health responsiveness.
"""

import argparse
import json
import os
import subprocess
import sys
import time
import urllib.request


def run_cmd(cmd: list[str], env: dict[str, str] | None = None, check: bool = True) -> subprocess.CompletedProcess:
    return subprocess.run(cmd, env=env, text=True, capture_output=True, check=check)


def inspect_oom_state(container: str) -> tuple[str, int, bool]:
    res = run_cmd(
        [
            "docker", "inspect", container,
            "--format", "{{.State.Status}}|{{.State.ExitCode}}|{{.State.OOMKilled}}",
        ],
        check=False,
    )
    if res.returncode != 0:
        raise RuntimeError(f"Container '{container}' not found.")

    parts = res.stdout.strip().split("|")
    status = parts[0]
    exit_code = int(parts[1])
    oom_killed = parts[2].lower() == "true"
    return status, exit_code, oom_killed


def wait_for_health(url: str, timeout: int = 15) -> dict | None:
    for _ in range(timeout):
        try:
            with urllib.request.urlopen(url, timeout=2.0) as resp:
                if resp.status == 200:
                    return json.loads(resp.read().decode("utf-8"))
        except Exception:
            time.sleep(1)
    return None


def main() -> int:
    parser = argparse.ArgumentParser(description="Automated OOM-Kill Recovery Tool")
    parser.add_argument("--container", default="scenario-oom-worker", help="Target container name")
    parser.add_argument("--compose-dir", default="../../01-simulation", help="Directory containing docker-compose.yml")
    parser.add_argument("--max-cache-items", type=int, default=3, help="Bounded MAX_CACHE_ITEMS value")
    parser.add_argument("--health-url", default="http://localhost:8085/health", help="Worker health endpoint")
    parser.add_argument("--dry-run", action="store_true", help="Preview recovery actions without modifying state")
    args = parser.parse_args()

    try:
        status, exit_code, oom_killed = inspect_oom_state(args.container)
    except RuntimeError as e:
        print(f"[ERROR] {e}")
        return 1

    print(f"[INFO] Container state: status={status}, exit_code={exit_code}, oom_killed={oom_killed}")

    if not oom_killed and exit_code != 137 and status == "running":
        print("[INFO] Container is running without OOM termination. Checking if cache is bounded...")

    compose_file = os.path.abspath(os.path.join(os.path.dirname(__file__), args.compose_dir, "docker-compose.yml"))
    if not os.path.exists(compose_file):
        compose_file = os.path.abspath(os.path.join(args.compose_dir, "docker-compose.yml"))

    if args.dry_run:
        print(f"[DRY-RUN] Would redeploy {compose_file} with MAX_CACHE_ITEMS={args.max_cache_items}")
        print(f"[DRY-RUN] Would verify {args.health_url} returns max_cache_items={args.max_cache_items}")
        return 0

    env = os.environ.copy()
    env["MAX_CACHE_ITEMS"] = str(args.max_cache_items)

    print(f"[ACTION] Redeploying container with MAX_CACHE_ITEMS={args.max_cache_items}...")
    run_cmd(["docker", "compose", "-f", compose_file, "up", "-d"], env=env)

    health = wait_for_health(args.health_url)
    if not health:
        print("[ERROR] Worker failed to respond on /health after restart.")
        return 1

    print(f"[PASS] Worker is healthy: {json.dumps(health)}")
    if health.get("max_cache_items") != args.max_cache_items:
        print("[WARN] max_cache_items in /health does not match requested cap.")
        return 1

    print("[COMPLETED] OOM recovery succeeded with bounded cache configuration.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
