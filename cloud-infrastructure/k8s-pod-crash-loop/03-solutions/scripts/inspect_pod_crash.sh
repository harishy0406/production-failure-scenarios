#!/usr/bin/env bash
# Diagnostic helper: inspects pod status, previous crash logs, and ConfigMap keys.
set -euo pipefail

NAMESPACE="${1:-crashloop-lab}"
LABEL="${2:-app=orders-worker}"

echo "=== [1/3] Pod Status ==="
kubectl get pods -n "$NAMESPACE" -l "$LABEL"

POD_NAME=$(kubectl get pods -n "$NAMESPACE" -l "$LABEL" --sort-by=.metadata.creationTimestamp -o jsonpath='{.items[-1].metadata.name}' || true)
if [ -z "$POD_NAME" ]; then
    echo "No pods found for selector $LABEL in $NAMESPACE"
    exit 1
fi

echo "=== [2/3] Previous Container Logs ($POD_NAME) ==="
kubectl logs -n "$NAMESPACE" "$POD_NAME" --previous || echo "No previous container logs available."

echo "=== [3/3] ConfigMap orders-config Keys ==="
kubectl get configmap orders-config -n "$NAMESPACE" -o jsonpath='{.data}' || true
echo ""
