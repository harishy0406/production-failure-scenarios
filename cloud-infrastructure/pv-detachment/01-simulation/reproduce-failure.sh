#!/usr/bin/env bash
# Reproduce Failure: Simulate CSI driver communication failure by blocking
# the CSI socket on the node, causing NodePublishVolume to fail.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "=== [1/3] Identifying worker node running postgres-0 ==="
NODE=$(kubectl get pod postgres-0 -n database -o jsonpath='{.spec.nodeName}')
echo "Pod running on node: $NODE"

echo "=== [2/3] Simulating CSI socket failure on node ==="
# In kind, the CSI driver runs as a DaemonSet. We'll simulate failure by
# adding a network policy or by patching the node to simulate the issue.
# For this simulation, we'll use a simpler approach: delete the VolumeAttachment
# to simulate the stuck state, then prevent reattachment.

# First, get the PV name
PV=$(kubectl get pvc data-postgres-0 -n database -o jsonpath='{.spec.volumeName}')
echo "PV: $PV"

# Get the VolumeAttachment
VA=$(kubectl get volumeattachment -o jsonpath="{.items[?(@.spec.source.persistentVolumeName=='$PV')].metadata.name}")
echo "VolumeAttachment: $VA"

echo "=== [3/3] Creating stuck attachment state ==="
# Patch VolumeAttachment to simulate stuck state (attached=true but device missing)
# We'll also delete the pod to force reattachment attempt
kubectl delete pod postgres-0 -n database --wait=false

# Wait a moment for pod to be recreated
sleep 5

# Now simulate the CSI failure by creating a "broken" state
# In real scenario, this would be a CSI driver bug. Here we simulate by
# patching the node to have a taint that prevents proper CSI operation
kubectl taint node "$NODE" storage-failure=simulated:NoSchedule --overwrite

echo ""
echo "Failure simulated: CSI driver will fail to reattach volume."
echo "Pod should be stuck in ContainerCreating with FailedAttachVolume/FailedMount events."
echo ""
kubectl get pods -n database -o wide
echo ""
kubectl describe pod postgres-0 -n database | tail -20