#!/usr/bin/env python3
"""
Automated RBAC remediation tool for over-permissive ServiceAccounts.
Ensures the least-privilege Role/RoleBinding is applied, removes wildcard
ClusterRoleBindings bound to the target ServiceAccount, and verifies boundaries.
"""

import argparse
import json
import os
import subprocess
import sys


def run_cmd(cmd: list[str], check: bool = True) -> subprocess.CompletedProcess:
    return subprocess.run(cmd, text=True, capture_output=True, check=check)


def is_wildcard_clusterrole(role_name: str) -> bool:
    res = run_cmd(["kubectl", "get", "clusterrole", role_name, "-o", "json"], check=False)
    if res.returncode != 0:
        return False
    data = json.loads(res.stdout)
    for rule in data.get("rules", []):
        if "*" in rule.get("verbs", []) or "*" in rule.get("resources", []):
            return True
    return False


def find_overpermissive_bindings(namespace: str, sa_name: str) -> list[tuple[str, str]]:
    res = run_cmd(["kubectl", "get", "clusterrolebindings", "-o", "json"], check=True)
    items = json.loads(res.stdout).get("items", [])
    offending: list[tuple[str, str]] = []
    for crb in items:
        crb_name = crb["metadata"]["name"]
        role_ref = crb.get("roleRef", {})
        role_name = role_ref.get("name", "")
        for subj in crb.get("subjects") or []:
            if (
                subj.get("kind") == "ServiceAccount"
                and subj.get("name") == sa_name
                and subj.get("namespace") == namespace
            ):
                if role_name == "cluster-admin" or is_wildcard_clusterrole(role_name):
                    offending.append((crb_name, role_name))
    return offending


def main() -> int:
    parser = argparse.ArgumentParser(description="Remediate over-permissive Kubernetes ServiceAccount RBAC")
    parser.add_argument("--namespace", default="rbac-lab", help="Target namespace")
    parser.add_argument("--sa", default="reporting-sa", help="Target ServiceAccount name")
    parser.add_argument(
        "--least-priv-manifest",
        default="../../01-simulation/k8s/role-least-privilege.yaml",
        help="Path to least-privilege Role/RoleBinding manifest",
    )
    parser.add_argument("--dry-run", action="store_true", help="Preview remediation without modifying cluster")
    args = parser.parse_args()

    manifest = os.path.abspath(os.path.join(os.path.dirname(__file__), args.least_priv_manifest))
    if not os.path.exists(manifest):
        manifest = os.path.abspath(args.least_priv_manifest)

    print(f"[INFO] Auditing ClusterRoleBindings for {args.namespace}:{args.sa}...")
    offending = find_overpermissive_bindings(args.namespace, args.sa)
    if not offending:
        print("[INFO] No over-permissive wildcard ClusterRoleBindings found.")
    else:
        for crb_name, role_name in offending:
            print(f"[DETECTED] ClusterRoleBinding '{crb_name}' grants wildcard ClusterRole '{role_name}'")

    if args.dry_run:
        print(f"[DRY-RUN] Would apply least-privilege manifest: {manifest}")
        for crb_name, role_name in offending:
            print(f"[DRY-RUN] Would delete ClusterRoleBinding '{crb_name}' (and custom ClusterRole '{role_name}' if not cluster-admin)")
        return 0

    if os.path.exists(manifest):
        print(f"[ACTION] Applying least-privilege Role/RoleBinding from {manifest}...")
        run_cmd(["kubectl", "apply", "-f", manifest])

    for crb_name, role_name in offending:
        print(f"[ACTION] Deleting ClusterRoleBinding '{crb_name}'...")
        run_cmd(["kubectl", "delete", "clusterrolebinding", crb_name, "--ignore-not-found=true"])
        if role_name != "cluster-admin" and not role_name.startswith("system:"):
            print(f"[ACTION] Deleting custom wildcard ClusterRole '{role_name}'...")
            run_cmd(["kubectl", "delete", "clusterrole", role_name, "--ignore-not-found=true"])

    sa_identity = f"system:serviceaccount:{args.namespace}:{args.sa}"
    can_secrets = run_cmd(
        ["kubectl", "auth", "can-i", "get", "secrets", "-n", "kube-system", f"--as={sa_identity}"],
        check=False,
    ).stdout.strip()
    can_configmaps = run_cmd(
        ["kubectl", "auth", "can-i", "get", "configmaps", "-n", args.namespace, f"--as={sa_identity}"],
        check=False,
    ).stdout.strip()

    if can_secrets == "yes":
        print(f"[FAIL] {sa_identity} can still read secrets in kube-system!")
        return 1
    if can_configmaps != "yes":
        print(f"[FAIL] {sa_identity} lost required read access to configmaps in {args.namespace}!")
        return 1

    print("[COMPLETED] Least-privilege RBAC enforced and verified.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
