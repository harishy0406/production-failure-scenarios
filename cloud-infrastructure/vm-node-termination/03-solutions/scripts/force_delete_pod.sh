#!/usr/bin/env bash
# Force delete a stuck pod on a terminated node.
# Usage: ./force_delete_pod.sh <pod-name> <namespace> [--dry-run]
set -euo pipefail

POD_NAME="${1:-}"
NAMESPACE="${2:-}"
DRY_RUN="${3:-}"

if [[ -z "$POD_NAME" || -z "$NAMESPACE" ]]; then
    echo "Usage: $0 <pod-name> <namespace> [--dry-run]"
    exit 1
fi

echo "=== Force deleting pod $POD_NAME in namespace $NAMESPACE ==="

if [[ "$DRY_RUN" == "--dry-run" ]]; then
    echo "[DRY RUN] Would execute: kubectl delete pod $POD_NAME -n $NAMESPACE --grace-period=0 --force"
    exit 0
fi

docker exec vm-termination-kind-control kubectl delete pod "$POD_NAME" -n "$NAMESPACE" --grace-period=0 --force

echo "Pod force deleted. Verify rescheduling with: kubectl get pods -n $NAMESPACE -o wide"