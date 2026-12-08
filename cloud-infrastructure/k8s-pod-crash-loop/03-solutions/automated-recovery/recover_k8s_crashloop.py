#!/usr/bin/env python3
"""
Automated Kubernetes CrashLoopBackOff recovery tool.
Inspects ConfigMap orders-config for missing required keys, restores configmap.yaml,
triggers a Deployment rollout restart, and waits for Ready status.
"""

import argparse
import json
import os
import subprocess
import sys


def run_cmd(cmd: list[str], check: bool = True) -> subprocess.CompletedProcess:
    return subprocess.run(cmd, text=True, capture_output=True, check=check)


def main() -> int:
    parser = argparse.ArgumentParser(description="Automated Kubernetes CrashLoopBackOff Recovery")
    parser.add_argument("--namespace", default="crashloop-lab", help="Target Kubernetes namespace")
    parser.add_argument("--deployment", default="orders-worker", help="Deployment name")
    parser.add_argument("--configmap", default="orders-config", help="ConfigMap name")
    parser.add_argument("--healthy-manifest", default="../../01-simulation/k8s/configmap.yaml", help="Path to valid ConfigMap YAML")
    parser.add_argument("--dry-run", action="store_true", help="Preview recovery steps without modifying cluster")
    args = parser.parse_args()

    manifest = os.path.abspath(os.path.join(os.path.dirname(__file__), args.healthy_manifest))
    if not os.path.exists(manifest):
        manifest = os.path.abspath(args.healthy_manifest)

    if not os.path.exists(manifest):
        print(f"[ERROR] Healthy ConfigMap manifest not found: {manifest}")
        return 1

    print(f"[INFO] Inspecting ConfigMap/{args.configmap} in namespace '{args.namespace}'...")
    cm_res = run_cmd(
        ["kubectl", "get", "configmap", args.configmap, "-n", args.namespace, "-o", "json"],
        check=False,
    )
    if cm_res.returncode != 0:
        print(f"[ERROR] Failed to read ConfigMap: {cm_res.stderr.strip()}")
        return 1

    data = json.loads(cm_res.stdout).get("data", {})
    missing_keys = [k for k in ("DB_HOST", "APP_ENV") if not data.get(k)]
    if missing_keys:
        print(f"[DETECTED] ConfigMap/{args.configmap} is missing required keys: {', '.join(missing_keys)}")
    else:
        print(f"[INFO] ConfigMap/{args.configmap} already contains required keys.")

    if args.dry_run:
        print(f"[DRY-RUN] Would apply {manifest}")
        print(f"[DRY-RUN] Would run kubectl rollout restart deployment/{args.deployment} -n {args.namespace}")
        return 0

    print(f"[ACTION] Applying healthy ConfigMap from {manifest}...")
    run_cmd(["kubectl", "apply", "-f", manifest])

    print(f"[ACTION] Restarting deployment/{args.deployment}...")
    run_cmd(["kubectl", "rollout", "restart", f"deployment/{args.deployment}", "-n", args.namespace])

    print(f"[WAIT] Waiting for deployment/{args.deployment} rollout to complete...")
    rollout = run_cmd(
        ["kubectl", "rollout", "status", f"deployment/{args.deployment}", "-n", args.namespace, "--timeout=60s"],
        check=False,
    )
    if rollout.returncode != 0:
        print(f"[FAIL] Rollout did not succeed: {rollout.stderr.strip()}")
        return 1

    print(f"[COMPLETED] deployment/{args.deployment} recovered and is Ready.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
