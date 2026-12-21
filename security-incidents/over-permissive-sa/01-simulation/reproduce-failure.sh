#!/usr/bin/env bash
# Failure Injection: binds a wildcard ClusterRole (*/*/*) to reporting-sa.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

SA="system:serviceaccount:rbac-lab:reporting-sa"

echo "=== [WARNING] Simulating Over-Permissive Service Account ==="

if ! kubectl get sa reporting-sa -n rbac-lab >/dev/null 2>&1; then
    echo "Error: ServiceAccount reporting-sa not found in rbac-lab. Run setup.sh first."
    exit 1
fi

echo "Applying wildcard ClusterRole and ClusterRoleBinding..."
kubectl apply -f k8s/role-overpermissive.yaml

CAN_READ_SECRETS=$(kubectl auth can-i get secrets -n kube-system --as="$SA" || true)
CAN_DELETE_PODS=$(kubectl auth can-i delete pods --all-namespaces --as="$SA" || true)

echo "Effective permission check for ${SA}:"
echo "  get secrets (kube-system): ${CAN_READ_SECRETS}"
echo "  delete pods (all namespaces): ${CAN_DELETE_PODS}"

if [ "$CAN_READ_SECRETS" = "yes" ] && [ "$CAN_DELETE_PODS" = "yes" ]; then
    echo "=== [INCIDENT CONFIRMED] reporting-sa now has cluster-admin equivalent access! ==="
else
    echo "Unexpected RBAC state: secrets=${CAN_READ_SECRETS}, delete_pods=${CAN_DELETE_PODS}"
fi
