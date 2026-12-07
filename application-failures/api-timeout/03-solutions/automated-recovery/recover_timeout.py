#!/usr/bin/env python3
"""
Automated upstream timeout recovery tool.
Inspects gateway timeout/circuit-breaker settings, redeploys gateway with strict
UPSTREAM_TIMEOUT_SEC and CIRCUIT_BREAKER_ENABLED=true, resets upstream delay if requested,
and verifies end-to-end /checkout health.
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


def get_json(url: str, timeout: float = 3.0) -> dict | None:
    try:
        with urllib.request.urlopen(url, timeout=timeout) as resp:
            return json.loads(resp.read().decode("utf-8"))
    except Exception:
        return None


def post_json(url: str, payload: dict, timeout: float = 5.0) -> tuple[int, dict]:
    req = urllib.request.Request(
        url,
        data=json.dumps(payload).encode("utf-8"),
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return resp.status, json.loads(resp.read().decode("utf-8"))


def main() -> int:
    parser = argparse.ArgumentParser(description="Automated Upstream Timeout Recovery Tool")
    parser.add_argument("--compose-dir", default="../../01-simulation", help="Path to docker-compose.yml dir")
    parser.add_argument("--gateway-url", default="http://localhost:8086", help="Gateway base URL")
    parser.add_argument("--upstream-url", default="http://localhost:9001", help="Upstream base URL")
    parser.add_argument("--timeout-sec", type=float, default=2.0, help="Client timeout to enforce")
    parser.add_argument("--keep-upstream-delay", action="store_true", help="Do not reset upstream delay to 0.05s")
    parser.add_argument("--dry-run", action="store_true", help="Preview recovery without modifying containers")
    args = parser.parse_args()

    status = get_json(f"{args.gateway_url}/status")
    print(f"[INFO] Current gateway status: {status}")

    compose_file = os.path.abspath(os.path.join(os.path.dirname(__file__), args.compose_dir, "docker-compose.yml"))
    if not os.path.exists(compose_file):
        compose_file = os.path.abspath(os.path.join(args.compose_dir, "docker-compose.yml"))

    if args.dry_run:
        print(f"[DRY-RUN] Would redeploy gateway via {compose_file} with UPSTREAM_TIMEOUT_SEC={args.timeout_sec}, CIRCUIT_BREAKER_ENABLED=true")
        if not args.keep_upstream_delay:
            print(f"[DRY-RUN] Would reset upstream delay via POST {args.upstream_url}/admin/delay to 0.05s")
        return 0

    env = os.environ.copy()
    env["UPSTREAM_TIMEOUT_SEC"] = str(args.timeout_sec)
    env["CIRCUIT_BREAKER_ENABLED"] = "true"

    print(f"[ACTION] Redeploying gateway with UPSTREAM_TIMEOUT_SEC={args.timeout_sec} and circuit breaker enabled...")
    run_cmd(["docker", "compose", "-f", compose_file, "up", "-d", "gateway"], env=env)
    time.sleep(2)

    if not args.keep_upstream_delay:
        print("[ACTION] Resetting upstream payment delay to 0.05s...")
        post_json(f"{args.upstream_url}/admin/delay", {"delay_sec": 0.05})

    new_status = get_json(f"{args.gateway_url}/status")
    print(f"[INFO] Updated gateway status: {new_status}")
    if not new_status or new_status.get("upstream_timeout_sec") != args.timeout_sec:
        print("[FAIL] Gateway did not apply requested timeout configuration.")
        return 1

    code, body = post_json(f"{args.gateway_url}/checkout", {})
    if code != 200 or body.get("status") != "ok":
        print(f"[FAIL] Checkout verification failed: code={code}, body={body}")
        return 1

    print(f"[COMPLETED] Gateway timeout recovery verified: {body}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
