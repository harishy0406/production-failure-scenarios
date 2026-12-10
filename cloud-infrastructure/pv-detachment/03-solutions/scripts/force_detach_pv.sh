#!/usr/bin/env bash
# Force detach a stuck PersistentVolume by deleting VolumeAttachment.
# Usage: ./force_detach_pv.sh <pvc-name> <namespace> [--dry-run]
set -euo pipefail

PVC_NAME="${1:-}"
NAMESPACE="${2:-}"
DRY_RUN="${3:-}"

if [[ -z "$PVC_NAME" || -z "$NAMESPACE" ]]; then
    echo "Usage: $0 <pvc-name> <namespace> [--dry-run]"
    exit 1
fi

echo "=== Finding PV for PVC $PVC_NAME in namespace $NAMESPACE ==="
PV=$(kubectl get pvc "$PVC_NAME" -n "$NAMESPACE" -o jsonpath='{.spec.volumeName}' 2>/dev/null)

if [[ -z "$PV" ]]; then
    echo "PVC not found or not bound"
    exit 1
fi

echo "PV: $PV"

echo "=== Finding VolumeAttachment ==="
VA=$(kubectl get volumeattachment -o jsonpath="{.items[?(@.spec.source.persistentVolumeName=='$PV')].metadata.name}")

if [[ -z "$VA" ]]; then
    echo "No VolumeAttachment found for PV $PV"
    exit 0
fi

echo "VolumeAttachment: $VA"

ATTACHED=$(kubectl get volumeattachment "$VA" -o jsonpath='{.status.attached}')
NODE=$(kubectl get volumeattachment "$VA" -o jsonpath='{.spec.nodeName}')

echo "Attached: $ATTACHED"
echo "Node: $NODE"

if [[ "$ATTACHED" != "true" ]]; then
    echo "VolumeAttachment already detached"
    exit 0
fi

if [[ "$DRY_RUN" == "--dry-run" ]]; then
    echo "[DRY RUN] Would delete VolumeAttachment $VA"
    exit 0
fi

echo "=== Deleting VolumeAttachment to force detach ==="
kubectl delete volumeattachment "$VA" --wait=false

echo "=== Waiting for VolumeAttachment to be deleted ==="
for _ in {1..30}; do
    if ! kubectl get volumeattachment "$VA" >/dev/null 2>&1; then
        echo "VolumeAttachment deleted"
        break
    fi
    sleep 1
done

echo "Force detach complete. Pod reschedule will trigger reattachment."