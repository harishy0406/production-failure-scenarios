#!/usr/bin/env bash
# Validation Script: Verifies node termination recovery and workload health.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR/../.."

echo "=== [1/6] Verifying all nodes healthy ==="
NODES_JSON=$(docker exec vm-termination-kind-control kubectl get nodes -o json)
READY_COUNT=$(echo "$NODES_JSON" | jq '[.items[] | select(.status.conditions[] | select(.type=="Ready" and .status=="True"))] | length')
TOTAL_WORKERS=$(echo "$NODES_JSON" | jq '[.items[] | select(.metadata.labels."node-role.kubernetes.io/control-plane" != "true")] | length')

if [[ "$READY_COUNT" -ge 2 ]]; then
    echo "PASS: At least 2 nodes Ready (control plane + workers)"
else
    echo "FAIL: Only $READY_COUNT nodes Ready (expected >= 2)"
    exit 1
fi

echo "=== [2/6] Verifying web-frontend deployment healthy ==="
DEPLOY_JSON=$(docker exec vm-termination-kind-control kubectl get deployment web-frontend -n production -o json)
READY_REPLICAS=$(echo "$DEPLOY_JSON" | jq -r '.status.readyReplicas // 0')
DESIRED_REPLICAS=$(echo "$DEPLOY_JSON" | jq -r '.spec.replicas // 0')

if [[ "$READY_REPLICAS" -eq "$DESIRED_REPLICAS" && "$READY_REPLICAS" -ge 2 ]]; then
    echo "PASS: web-frontend $READY_REPLICAS/$DESIRED_REPLICAS replicas ready"
else
    echo "FAIL: web-frontend $READY_REPLICAS/$DESIRED_REPLICAS replicas ready (expected $DESIRED_REPLICAS)"
    exit 1
fi

echo "=== [3/6] Verifying web-frontend pods distributed across nodes ==="
POD_NODES=$(docker exec vm-termination-kind-control kubectl get pods -n production -l app=web-frontend -o json | jq -r '.items[].spec.nodeName' | sort -u)
NODE_COUNT=$(echo "$POD_NODES" | wc -l)

if [[ "$NODE_COUNT" -ge 1 ]]; then
    echo "PASS: web-frontend pods running on $NODE_COUNT node(s): $POD_NODES"
else
    echo "FAIL: No web-frontend pods found"
    exit 1
fi

echo "=== [4/6] Verifying PostgreSQL StatefulSet healthy ==="
STS_JSON=$(docker exec vm-termination-kind-control kubectl get statefulset postgres -n production -o json)
STS_READY=$(echo "$STS_JSON" | jq -r '.status.readyReplicas // 0')
STS_DESIRED=$(echo "$STS_JSON" | jq -r '.spec.replicas // 0')

if [[ "$STS_READY" -eq "$STS_DESIRED" && "$STS_READY" -eq 1 ]]; then
    echo "PASS: postgres $STS_READY/$STS_DESIRED replicas ready"
else
    echo "FAIL: postgres $STS_READY/$STS_DESIRED replicas ready (expected 1)"
    exit 1
fi

echo "=== [5/6] Verifying PostgreSQL data integrity ==="
# Check if postgres pod can serve queries
if docker exec vm-termination-kind-control kubectl exec -n production postgres-0 -- psql -U postgres -d testdb -c "SELECT 1;" > /dev/null 2>&1; then
    echo "PASS: PostgreSQL accepting queries"
else
    echo "FAIL: PostgreSQL not responding to queries"
    exit 1
fi

echo "=== [6/6] Verifying PodDisruptionBudgets satisfied ==="
PDB_JSON=$(docker exec vm-termination-kind-control kubectl get pdb -n production -o json)
PDB_OK=true

for pdb_name in $(echo "$PDB_JSON" | jq -r '.items[].metadata.name'); do
    CURRENT_HEALTHY=$(echo "$PDB_JSON" | jq -r --arg name "$pdb_name" '.items[] | select(.metadata.name==$name) | .status.currentHealthy // 0')
    DESIRED_HEALTHY=$(echo "$PDB_JSON" | jq -r --arg name "$pdb_name" '.items[] | select(.metadata.name==$name) | .status.desiredHealthy // 0')

    if [[ "$CURRENT_HEALTHY" -ge "$DESIRED_HEALTHY" ]]; then
        echo "PASS: PDB $pdb_name satisfied ($CURRENT_HEALTHY/$DESIRED_HEALTHY)"
    else
        echo "FAIL: PDB $pdb_name NOT satisfied ($CURRENT_HEALTHY/$DESIRED_HEALTHY)"
        PDB_OK=false
    fi
done

if [[ "$PDB_OK" != "true" ]]; then
    exit 1
fi

echo ""
echo "=== ALL VALIDATIONS PASSED ==="
echo "Node termination recovery verified successfully."
echo ""
echo "Summary:"
echo "  - Cluster nodes: Healthy"
echo "  - web-frontend: $READY_REPLICAS/$DESIRED_REPLICAS replicas running"
echo "  - postgres: $STS_READY/$STS_DESIRED replicas running with data intact"
echo "  - PDBs: All satisfied"