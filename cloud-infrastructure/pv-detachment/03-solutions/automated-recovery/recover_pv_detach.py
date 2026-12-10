#!/usr/bin/env python3
"""
Automated PV Detachment Recovery Tool

Detects stuck VolumeAttachments and pods with attachment/mount failures,
forces cleanup, and triggers reattachment.
"""

import argparse
import json
import subprocess
import sys
import time
from dataclasses import dataclass
from typing import List, Optional


@dataclass
class StuckAttachment:
    volume_attachment: str
    pv_name: str
    pvc_name: str
    namespace: str
    node: str
    pod_name: Optional[str] = None


def run_kubectl(args: List[str]) -> str:
    """Run kubectl command and return stdout."""
    cmd = ["kubectl"] + args
    result = subprocess.run(cmd, capture_output=True, text=True)
    if result.returncode != 0:
        raise RuntimeError(f"kubectl failed: {result.stderr}")
    return result.stdout


def run_kubectl_json(args: List[str]) -> dict:
    """Run kubectl with -o json and parse."""
    return json.loads(run_kubectl(args + ["-o", "json"]))


def find_stuck_attachments() -> List[StuckAttachment]:
    """Find VolumeAttachments that are stuck (attached=true but pod failing)."""
    stuck = []

    # Get all VolumeAttachments
    vas = run_kubectl_json(["get", "volumeattachment"])
    for va in vas.get("items", []):
        va_name = va["metadata"]["name"]
        pv_name = va["spec"]["source"]["persistentVolumeName"]
        node = va["spec"]["nodeName"]
        attached = va.get("status", {}).get("attached", False)

        if not attached:
            continue

        # Find PVC for this PV
        pv = run_kubectl_json(["get", "pv", pv_name])
        claim_ref = pv.get("spec", {}).get("claimRef")
        if not claim_ref:
            continue

        pvc_name = claim_ref["name"]
        namespace = claim_ref["namespace"]

        # Check if pod using this PVC is failing
        pod_name = None
        pods = run_kubectl_json(["get", "pods", "-n", namespace])
        for pod in pods.get("items", []):
            for vol in pod["spec"].get("volumes", []):
                pvc = vol.get("persistentVolumeClaim", {})
                if pvc.get("claimName") == pvc_name:
                    pod_name = pod["metadata"]["name"]
                    # Check pod status
                    conditions = {c["type"]: c["status"] for c in pod.get("status", {}).get("conditions", [])}
                    if conditions.get("Ready") != "True":
                        stuck.append(StuckAttachment(
                            volume_attachment=va_name,
                            pv_name=pv_name,
                            pvc_name=pvc_name,
                            namespace=namespace,
                            node=node,
                            pod_name=pod_name
                        ))
                    break

    return stuck


def get_pod_events(namespace: str, pod_name: str) -> List[dict]:
    """Get events for a pod."""
    events = run_kubectl_json(["get", "events", "-n", namespace, "--field-selector", f"involvedObject.name={pod_name}"])
    return events.get("items", [])


def has_attachment_failure(events: List[dict]) -> bool:
    """Check if events indicate attachment/mount failure."""
    for event in events:
        reason = event.get("reason", "")
        if reason in ("FailedAttachVolume", "FailedMount", "FailedAttachVolumeAttachment"):
            return True
    return False


def force_detach(va_name: str, dry_run: bool) -> bool:
    """Delete VolumeAttachment to force detach."""
    if dry_run:
        print(f"[DRY RUN] Would delete VolumeAttachment: {va_name}")
        return True
    try:
        run_kubectl(["delete", "volumeattachment", va_name, "--wait=false"])
        print(f"Deleted VolumeAttachment: {va_name}")
        return True
    except RuntimeError as e:
        print(f"Failed to delete VolumeAttachment {va_name}: {e}")
        return False


def wait_for_va_deleted(va_name: str, timeout: int = 60) -> bool:
    """Wait for VolumeAttachment to be deleted."""
    start = time.time()
    while time.time() - start < timeout:
        try:
            run_kubectl(["get", "volumeattachment", va_name])
            time.sleep(2)
        except RuntimeError:
            return True
    return False


def trigger_reattachment(pod_name: str, namespace: str, dry_run: bool) -> bool:
    """Delete pod to trigger reattachment via StatefulSet/Deployment."""
    if dry_run:
        print(f"[DRY RUN] Would delete pod: {pod_name} in {namespace}")
        return True
    try:
        run_kubectl(["delete", "pod", pod_name, "-n", namespace, "--wait=false"])
        print(f"Deleted pod: {pod_name} (will be recreated)")
        return True
    except RuntimeError as e:
        print(f"Failed to delete pod {pod_name}: {e}")
        return False


def wait_pod_ready(pod_name: str, namespace: str, timeout: int = 180) -> bool:
    """Wait for pod to become ready."""
    print(f"Waiting for pod {pod_name} to be ready...")
    try:
        run_kubectl(["wait", "--for=condition=ready", f"pod/{pod_name}", "-n", namespace, f"--timeout={timeout}s"])
        print(f"Pod {pod_name} is ready")
        return True
    except RuntimeError:
        print(f"Pod {pod_name} did not become ready within {timeout}s")
        return False


def main():
    parser = argparse.ArgumentParser(description="Automated PV Detachment Recovery")
    parser.add_argument("--namespace", default="database", help="Namespace to check (default: database)")
    parser.add_argument("--dry-run", action="store_true", help="Preview actions without executing")
    parser.add_argument("--force", action="store_true", help="Force recovery even without attachment failure events")
    args = parser.parse_args()

    print("=== PV Detachment Recovery Tool ===")
    print(f"Namespace: {args.namespace}")
    print(f"Dry Run: {args.dry_run}")
    print()

    # Find stuck attachments
    print("Scanning for stuck VolumeAttachments...")
    stuck = find_stuck_attachments()

    if not stuck:
        print("No stuck attachments found.")
        return 0

    print(f"Found {len(stuck)} potentially stuck attachment(s):")
    for sa in stuck:
        print(f"  - VA: {sa.volume_attachment}")
        print(f"    PV: {sa.pv_name}")
        print(f"    PVC: {sa.pvc_name} (ns: {sa.namespace})")
        print(f"    Node: {sa.node}")
        print(f"    Pod: {sa.pod_name}")
        print()

    all_success = True
    for sa in stuck:
        print(f"--- Processing {sa.volume_attachment} ---")

        # Verify attachment failure events
        if sa.pod_name:
            events = get_pod_events(sa.namespace, sa.pod_name)
            if not has_attachment_failure(events) and not args.force:
                print("  No attachment failure events detected. Use --force to override.")
                all_success = False
                continue

        # Force detach
        if not force_detach(sa.volume_attachment, args.dry_run):
            all_success = False
            continue

        # Wait for deletion
        if not args.dry_run:
            if not wait_for_va_deleted(sa.volume_attachment):
                print("  Timeout waiting for VolumeAttachment deletion")
                all_success = False
                continue

        # Trigger reattachment
        if sa.pod_name:
            if not trigger_reattachment(sa.pod_name, sa.namespace, args.dry_run):
                all_success = False
                continue

        # Wait for pod ready
        if sa.pod_name and not args.dry_run:
            if not wait_pod_ready(sa.pod_name, sa.namespace):
                all_success = False
                continue

        print(f"  Recovery completed for {sa.volume_attachment}")
        print()

    if args.dry_run:
        print("=== DRY RUN COMPLETE ===")
        print("Run without --dry-run to execute recovery.")
    elif all_success:
        print("=== RECOVERY COMPLETE: All volumes reattached ===")
    else:
        print("=== RECOVERY PARTIAL: Some volumes could not be recovered ===")
        return 1

    return 0


if __name__ == "__main__":
    sys.exit(main())