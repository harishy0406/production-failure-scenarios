#!/usr/bin/env python3
"""
Automated CoreDNS recovery tool.
Detects self-forwarding loops or missing internal.corp zones in Corefile,
restores Corefile.healthy, restarts CoreDNS, and verifies DNS + HTTP resolution.
"""

import argparse
import os
import shutil
import subprocess
import sys
import time


def run_cmd(cmd: list[str], check: bool = True) -> subprocess.CompletedProcess:
    return subprocess.run(cmd, text=True, capture_output=True, check=check)


def main() -> int:
    parser = argparse.ArgumentParser(description="Automated CoreDNS Configuration Recovery")
    parser.add_argument("--coredns-dir", default="../../01-simulation/coredns", help="Path to coredns config dir")
    parser.add_argument("--dns-container", default="scenario-coredns", help="CoreDNS container name")
    parser.add_argument("--client-container", default="scenario-dns-client", help="Client container name")
    parser.add_argument("--target-host", default="api.internal.corp", help="Internal hostname to verify")
    parser.add_argument("--expected-ip", default="172.28.0.20", help="Expected A record IP")
    parser.add_argument("--dry-run", action="store_true", help="Preview recovery without modifying files")
    args = parser.parse_args()

    base_dir = os.path.abspath(os.path.join(os.path.dirname(__file__), args.coredns_dir))
    if not os.path.isdir(base_dir):
        base_dir = os.path.abspath(args.coredns_dir)

    corefile = os.path.join(base_dir, "Corefile")
    healthy_corefile = os.path.join(base_dir, "Corefile.healthy")

    if not os.path.exists(corefile) or not os.path.exists(healthy_corefile):
        print(f"[ERROR] Corefile or Corefile.healthy not found in {base_dir}")
        return 1

    with open(corefile, "r", encoding="utf-8") as f:
        current_cfg = f.read()

    has_loop = "127.0.0.1:53" in current_cfg
    missing_zone = "internal.corp" not in current_cfg

    if has_loop or missing_zone:
        print(f"[DETECTED] Broken Corefile (loop={has_loop}, missing_zone={missing_zone}).")
    else:
        print("[INFO] Corefile already contains internal.corp zone without self-loop.")

    if args.dry_run:
        print(f"[DRY-RUN] Would copy {healthy_corefile} -> {corefile}")
        print(f"[DRY-RUN] Would restart {args.dns_container} and verify {args.target_host} -> {args.expected_ip}")
        return 0

    shutil.copyfile(healthy_corefile, corefile)
    print(f"[ACTION] Restored healthy Corefile at {corefile}")

    print(f"[ACTION] Restarting {args.dns_container}...")
    run_cmd(["docker", "restart", args.dns_container])
    time.sleep(3)

    dig_res = run_cmd(
        ["docker", "exec", args.client_container, "dig", "+short", "@172.28.0.10", args.target_host],
        check=False,
    )
    resolved_ip = dig_res.stdout.strip()
    if resolved_ip != args.expected_ip:
        print(f"[FAIL] Expected {args.expected_ip}, got '{resolved_ip}'")
        return 1

    print(f"[PASS] {args.target_host} resolved to {resolved_ip}")

    curl_res = run_cmd(
        ["docker", "exec", args.client_container, "curl", "-sf", "-o", "/dev/null", "-w", "%{http_code}", f"http://{args.target_host}"],
        check=False,
    )
    if curl_res.stdout.strip() != "200":
        print(f"[FAIL] HTTP check returned {curl_res.stdout.strip()}")
        return 1

    print("[COMPLETED] CoreDNS recovery verified end-to-end (HTTP 200).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
