#!/usr/bin/env bash
# Reproduce Failure: Simulate spot instance termination of a worker node.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "=== [1/4] Current cluster state before termination ==="
docker exec vm-termination-kind-control kubectl get nodes -L node-type
docker exec vm-termination-kind-control kubectl get pods -n production -o wide

echo ""
echo "=== [2/4] Identifying spot worker node to terminate ==="
SPOT_NODE=$(docker exec vm-termination-kind-control kubectl get nodes -l node-type=spot --no-headers -o custom-columns=NAME:.metadata.name | head -1)
echo "Target spot node: $SPOT_NODE"

PODS_ON_SPOT=$(docker exec vm-termination-kind-control kubectl get pods -n production --field-selector spec.nodeName="$SPOT_NODE" --no-headers -o custom-columns=NAME:.metadata.name)
echo "Pods running on spot node:"
echo "$PODS_ON_SPOT"

echo ""
echo "=== [3/4] Simulating spot instance interruption ==="
echo "In AWS, this would be triggered by:"
echo "  - Spot Instance Interruption Notice (2-min warning via metadata service)"
echo "  - EC2 Instance Termination via API/Console"
echo "  - Scheduled Maintenance Event"
echo ""
echo "Simulating by forcefully stopping the kind worker container..."

docker stop vm-termination-kind-worker1

echo ""
echo "=== [4/4] Observing immediate impact ==="
sleep 5
echo "Node status after termination:"
docker exec vm-termination-kind-control kubectl get nodes -L node-type

echo ""
echo "Pod status after termination (should show Terminating/Unknown):"
docker exec vm-termination-kind-control kubectl get pods -n production -o wide

echo ""
echo "Events showing node loss:"
docker exec vm-termination-kind-control kubectl get events -n production --sort-by=.metadata.creationTimestamp | tail -20

echo ""
echo "Failure reproduced: Spot worker node terminated."
echo "Pods on that node are now in Terminating/Unknown state."
echo "Run recovery scripts to restore service."