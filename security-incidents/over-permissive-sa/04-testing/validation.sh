#!/usr/bin/env bash
# Validation script: verifies least-privilege RBAC boundaries for reporting-sa.
set -euo pipefail

NAMESPACE="${1:-rbac-lab}"
SA_NAME="${2:-reporting-sa}"
SA="system:serviceaccount:${NAMESPACE}:${SA_NAME}"

echo "=== [1/4] Verifying Required Read Permissions in ${NAMESPACE} ==="
CM_OK=$(kubectl auth can-i get configmaps -n "$NAMESPACE" --as="$SA" 2>/dev/null || echo "no")
PODS_OK=$(kubectl auth can-i list pods -n "$NAMESPACE" --as="$SA" 2>/dev/null || echo "no")

if [ "$CM_OK" != "yes" ] || [ "$PODS_OK" != "yes" ]; then
    echo "[FAIL] Missing required permissions (configmaps=${CM_OK}, pods=${PODS_OK})!"
    exit 1
fi
echo "[PASS] Required read permissions are intact."

echo "=== [2/4] Verifying Secret Access Is Denied ==="
SECRETS_OK=$(kubectl auth can-i get secrets -n kube-system --as="$SA" 2>/dev/null || echo "no")
if [ "$SECRETS_OK" = "yes" ]; then
    echo "[FAIL] ${SA} can still read secrets in kube-system!"
    exit 1
fi
echo "[PASS] Access to kube-system secrets is denied."

echo "=== [3/4] Verifying Cluster-Wide Delete Is Denied ==="
DELETE_OK=$(kubectl auth can-i delete pods --all-namespaces --as="$SA" 2>/dev/null || echo "no")
if [ "$DELETE_OK" = "yes" ]; then
    echo "[FAIL] ${SA} can still delete pods across namespaces!"
    exit 1
fi
echo "[PASS] Cluster-wide pod deletion is denied."

echo "=== [4/4] Verifying Wildcard ClusterRoleBinding Is Removed ==="
if kubectl get clusterrolebinding reporting-overpermissive-binding >/dev/null 2>&1; then
    echo "[FAIL] ClusterRoleBinding reporting-overpermissive-binding still exists!"
    exit 1
fi
echo "[PASS] Wildcard ClusterRoleBinding has been removed."

echo "=== [ALL PASS] Least-privilege ServiceAccount RBAC verified! ==="
