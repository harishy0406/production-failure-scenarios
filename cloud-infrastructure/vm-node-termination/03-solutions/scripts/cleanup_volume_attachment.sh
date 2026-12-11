#!/usr/bin/env bash
# Clean up stuck VolumeAttachment on a terminated node.
# Usage: ./cleanup_volume_attachment.sh <node-name> [--dry-run]
set -euo pipefail

NODE_NAME="${1:-}"
DRY_RUN="${2:-}"

if [[ -z "$NODE_NAME" ]]; then
    echo "Usage: $0 <node-name> [--dry-run]"
    exit 1
fi

echo "=== Finding stuck VolumeAttachments on node $NODE_NAME ==="

ATTACHMENTS=$(docker exec vm-termination-kind-control kubectl get volumeattachment -o json | jq -r --arg node "$NODE_NAME" '.items[] | select(.spec.nodeName == $node) | .metadata.name')

if [[ -z "$ATTACHMENTS" ]]; then
    echo "No stuck VolumeAttachments found on node $NODE_NAME"
    exit 0
fi

echo "Found stuck attachments:"
echo "$ATTACHMENTS"

if [[ "$DRY_RUN" == "--dry-run" ]]; then
    echo "[DRY RUN] Would delete the above VolumeAttachments"
    exit 0
fi

for att in $ATTACHMENTS; do
    echo "Deleting VolumeAttachment: $att"
    docker exec vm-termination-kind-control kubectl delete volumeattachment "$att" --grace-period=0 --force
done

echo "VolumeAttachments cleaned up. Verify with: kubectl get volumeattachment"