#!/usr/bin/env bash
# Validation Script: Verifies PV recovery and workload health.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR/../.."

NAMESPACE="database"
POD="postgres-0"
PVC="data-postgres-0"

echo "=== [1/4] Verifying pod is Running and Ready ==="
PHASE=$(kubectl get pod "$POD" -n "$NAMESPACE" -o jsonpath='{.status.phase}')
READY=$(kubectl get pod "$POD" -n "$NAMESPACE" -o jsonpath='{.status.conditions[?(@.type=="Ready")].status}')

if [[ "$PHASE" == "Running" && "$READY" == "True" ]]; then
    echo "PASS: Pod $POD is Running and Ready"
else
    echo "FAIL: Pod $POD phase=$PHASE ready=$READY"
    exit 1
fi

echo "=== [2/4] Verifying PVC is Bound ==="
PVC_PHASE=$(kubectl get pvc "$PVC" -n "$NAMESPACE" -o jsonpath='{.status.phase}')
if [[ "$PVC_PHASE" == "Bound" ]]; then
    echo "PASS: PVC $PVC is Bound"
else
    echo "FAIL: PVC $PVC phase=$PVC_PHASE"
    exit 1
fi

echo "=== [3/4] Verifying no stale VolumeAttachments ==="
PV=$(kubectl get pvc "$PVC" -n "$NAMESPACE" -o jsonpath='{.spec.volumeName}')
STUCK_VA=$(kubectl get volumeattachment -o jsonpath="{.items[?(@.spec.source.persistentVolumeName=='$PV' && @.status.attached==true)].metadata.name}")

if [[ -z "$STUCK_VA" ]]; then
    echo "PASS: No stale VolumeAttachments"
else
    echo "FAIL: Stale VolumeAttachment found: $STUCK_VA"
    exit 1
fi

echo "=== [4/4] Verifying application data integrity ==="
# Test PostgreSQL connectivity and data
kubectl exec "$POD" -n "$NAMESPACE" -- pg_isready -U postgres > /dev/null 2>&1
if [[ $? -eq 0 ]]; then
    echo "PASS: PostgreSQL accepting connections"
else
    echo "FAIL: PostgreSQL not ready"
    exit 1
fi

# Create test table and verify persistence
kubectl exec "$POD" -n "$NAMESPACE" -- psql -U postgres -d testdb -c "CREATE TABLE IF NOT EXISTS recovery_test (id SERIAL PRIMARY KEY, ts TIMESTAMP DEFAULT NOW()); INSERT INTO recovery_test DEFAULT VALUES;" > /dev/null 2>&1
COUNT=$(kubectl exec "$POD" -n "$NAMESPACE" -- psql -U postgres -d testdb -t -c "SELECT COUNT(*) FROM recovery_test;" 2>/dev/null | tr -d ' ')

if [[ "$COUNT" -gt 0 ]]; then
    echo "PASS: Database write/read successful (rows: $COUNT)"
else
    echo "FAIL: Database write/read failed"
    exit 1
fi

echo ""
echo "=== ALL VALIDATIONS PASSED ==="
echo "PV detachment recovery verified successfully."