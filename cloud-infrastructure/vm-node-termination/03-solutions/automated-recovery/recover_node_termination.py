#!/usr/bin/env python3
"""
Automated Node Termination Recovery Tool

Detects terminated/unhealthy nodes, forces pod eviction, cleans up stuck volume attachments,
and verifies workload rescheduling on healthy nodes.

Supports --dry-run for safe preview.
"""

import argparse
import json
import subprocess
import sys
import time
from dataclasses import dataclass
from typing import List, Optional, Dict, Any
from enum import Enum


class NodeState(Enum):
    READY = "Ready"
    NOT_READY = "NotReady"
    UNKNOWN = "Unknown"
    TERMINATED = "Terminated"


@dataclass
class NodeInfo:
    name: str
    state: NodeState
    node_type: str  # spot, on-demand, control-plane
    pods: List[str]


@dataclass
class PodInfo:
    name: str
    namespace: str
    node: str
    status: str
    is_stateful: bool


def run_kubectl(args: List[str], capture=True) -> subprocess.CompletedProcess:
    """Run kubectl command via docker exec on kind control plane."""
    cmd = ["docker", "exec", "vm-termination-kind-control", "kubectl"] + args
    return subprocess.run(cmd, capture_output=capture, text=True)


def run_kubectl_json(args: List[str]) -> Dict[str, Any]:
    """Run kubectl and parse JSON output."""
    result = run_kubectl(args + ["-o", "json"])
    if result.returncode != 0:
        raise RuntimeError(f"kubectl failed: {result.stderr}")
    return json.loads(result.stdout) if result.stdout.strip() else {}


def get_nodes() -> List[NodeInfo]:
    """Get all nodes with their state and type."""
    result = run_kubectl_json(["get", "nodes", "-L", "node-type"])
    nodes = []
    for item in result.get("items", []):
        name = item["metadata"]["name"]
        conditions = item["status"].get("conditions", [])
        ready_cond = next((c for c in conditions if c["type"] == "Ready"), {})
        status = ready_cond.get("status", "Unknown")
        if status == "True":
            state = NodeState.READY
        elif status == "False":
            state = NodeState.NOT_READY
        else:
            state = NodeState.UNKNOWN

        labels = item["metadata"].get("labels", {})
        node_type = labels.get("node-type", "unknown")

        # Get pods on this node
        pods_result = run_kubectl_json(["get", "pods", "--all-namespaces", "--field-selector", f"spec.nodeName={name}"])
        pods = [p["metadata"]["name"] for p in pods_result.get("items", [])]

        nodes.append(NodeInfo(name=name, state=state, node_type=node_type, pods=pods))
    return nodes


def get_pods_on_node(node_name: str) -> List[PodInfo]:
    """Get all pods scheduled on a specific node."""
    result = run_kubectl_json(["get", "pods", "--all-namespaces", "--field-selector", f"spec.nodeName={node_name}"])
    pods = []
    for item in result.get("items", []):
        name = item["metadata"]["name"]
        namespace = item["metadata"]["namespace"]
        status = item["status"].get("phase", "Unknown")
        owner_refs = item["metadata"].get("ownerReferences", [])
        is_stateful = any(ref.get("kind") == "StatefulSet" for ref in owner_refs)
        pods.append(PodInfo(name=name, namespace=namespace, node=node_name, status=status, is_stateful=is_stateful))
    return pods


def get_volume_attachments() -> List[Dict[str, Any]]:
    """Get all VolumeAttachment objects."""
    try:
        result = run_kubectl_json(["get", "volumeattachment"])
        return result.get("items", [])
    except RuntimeError:
        return []


def find_stuck_attachments(node_name: str) -> List[str]:
    """Find VolumeAttachments stuck on a terminated node."""
    attachments = get_volume_attachments()
    stuck = []
    for att in attachments:
        spec = att.get("spec", {})
        if spec.get("nodeName") == node_name:
            stuck.append(att["metadata"]["name"])
    return stuck


def force_delete_pod(pod: PodInfo, dry_run: bool) -> bool:
    """Force delete a pod."""
    if dry_run:
        print(f"[DRY RUN] Would force delete pod {pod.name} in namespace {pod.namespace}")
        return True
    result = run_kubectl(["delete", "pod", pod.name, "-n", pod.namespace, "--grace-period=0", "--force"])
    if result.returncode == 0:
        print(f"Force deleted pod {pod.name} in namespace {pod.namespace}")
        return True
    else:
        print(f"Failed to delete pod {pod.name}: {result.stderr}")
        return False


def force_delete_volume_attachment(att_name: str, dry_run: bool) -> bool:
    """Force delete a VolumeAttachment."""
    if dry_run:
        print(f"[DRY RUN] Would force delete VolumeAttachment {att_name}")
        return True
    result = run_kubectl(["delete", "volumeattachment", att_name, "--grace-period=0", "--force"])
    if result.returncode == 0:
        print(f"Force deleted VolumeAttachment {att_name}")
        return True
    else:
        print(f"Failed to delete VolumeAttachment {att_name}: {result.stderr}")
        return False


def wait_for_pod_ready(pod_name: str, namespace: str, timeout: int = 120) -> bool:
    """Wait for a pod to become Ready."""
    start = time.time()
    while time.time() - start < timeout:
        result = run_kubectl(["get", "pod", pod_name, "-n", namespace, "-o", "jsonpath={.status.conditions[?(@.type==\"Ready\")].status}"])
        if result.stdout.strip() == "True":
            return True
        time.sleep(2)
    return False


def verify_workloads_healthy() -> bool:
    """Verify all production workloads are healthy."""
    # Check deployments
    result = run_kubectl_json(["get", "deployment", "-n", "production"])
    for dep in result.get("items", []):
        status = dep.get("status", {})
        ready = status.get("readyReplicas", 0)
        desired = status.get("replicas", 0)
        if ready != desired:
            print(f"Deployment {dep['metadata']['name']} not fully ready: {ready}/{desired}")
            return False

    # Check StatefulSets
    result = run_kubectl_json(["get", "statefulset", "-n", "production"])
    for sts in result.get("items", []):
        status = sts.get("status", {})
        ready = status.get("readyReplicas", 0)
        desired = sts.get("spec", {}).get("replicas", 0)
        if ready != desired:
            print(f"StatefulSet {sts['metadata']['name']} not fully ready: {ready}/{desired}")
            return False

    # Check PDBs
    result = run_kubctl_json(["get", "pdb", "-n", "production"])
    for pdb in result.get("items", []):
        status = pdb.get("status", {})
        current_healthy = status.get("currentHealthy", 0)
        desired_healthy = status.get("desiredHealthy", 0)
        if current_healthy < desired_healthy:
            print(f"PDB {pdb['metadata']['name']} not satisfied: {current_healthy}/{desired_healthy}")
            return False

    return True


def main():
    parser = argparse.ArgumentParser(description="Automated Node Termination Recovery")
    parser.add_argument("--dry-run", action="store_true", help="Preview actions without executing")
    parser.add_argument("--force", action="store_true", help="Force delete stuck resources")
    args = parser.parse_args()

    print("=== Node Termination Recovery Tool ===")
    print(f"Dry Run: {args.dry_run}")
    print(f"Force Mode: {args.force}")
    print()

    # Step 1: Detect unhealthy nodes
    print("--- Step 1: Detecting unhealthy nodes ---")
    nodes = get_nodes()
    unhealthy_nodes = [n for n in nodes if n.state != NodeState.READY and n.node_type != "control-plane"]

    if not unhealthy_nodes:
        print("No unhealthy worker nodes detected. Cluster is healthy.")
        return 0

    for node in unhealthy_nodes:
        print(f"  UNHEALTHY: {node.name} (state: {node.state.value}, type: {node.node_type})")
        print(f"    Pods on node: {node.pods}")

    # Step 2: Process each unhealthy node
    all_success = True
    for node in unhealthy_nodes:
        print(f"\n--- Processing node: {node.name} ---")

        # Get pods on this node
        pods = get_pods_on_node(node.name)
        if not pods:
            print("  No pods found on node")
            continue

        # Separate stateful and stateless pods
        stateful_pods = [p for p in pods if p.is_stateful]
        stateless_pods = [p for p in pods if not p.is_stateful]

        # Step 2a: Clean up stuck VolumeAttachments for stateful pods
        if stateful_pods:
            print(f"  Found {len(stateful_pods)} stateful pod(s)")
            stuck_attachments = find_stuck_attachments(node.name)
            if stuck_attachments:
                print(f"  Found {len(stuck_attachments)} stuck VolumeAttachment(s)")
                for att in stuck_attachments:
                    if args.force or args.dry_run:
                        force_delete_volume_attachment(att, args.dry_run)
                    else:
                        print(f"  Skipping VolumeAttachment {att} (use --force to delete)")
                        all_success = False

        # Step 2b: Force delete pods on unhealthy node
        print(f"  Force deleting {len(pods)} pod(s) on {node.name}")
        for pod in pods:
            if pod.status in ["Terminating", "Unknown", "Running"]:
                if args.force or args.dry_run:
                    force_delete_pod(pod, args.dry_run)
                else:
                    print(f"  Skipping pod {pod.name} (use --force to delete)")
                    all_success = False

    # Step 3: Wait for rescheduling and verify
    if not args.dry_run and all_success:
        print("\n--- Step 3: Waiting for pod rescheduling ---")
        time.sleep(10)  # Give scheduler time to act

        print("--- Step 4: Verifying workload health ---")
        if verify_workloads_healthy():
            print("\n=== RECOVERY COMPLETE: All workloads healthy ===")
        else:
            print("\n=== RECOVERY PARTIAL: Some workloads not yet healthy ===")
            all_success = False

    if args.dry_run:
        print("\n=== DRY RUN COMPLETE ===")
        print("Run with --force to execute recovery actions.")

    return 0 if all_success else 1


if __name__ == "__main__":
    sys.exit(main())