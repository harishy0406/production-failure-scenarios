#!/usr/bin/env bash
# Failure Injection: overwrites orders-config without DB_HOST and triggers a rollout restart.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

NAMESPACE="crashloop-lab"

echo "=== [WARNING] Simulating Kubernetes Pod CrashLoopBackOff ==="

if ! kubectl get deployment orders-worker -n "$NAMESPACE" >/dev/null 2>&1; then
    echo "Error: Deployment orders-worker not found in ${NAMESPACE}. Run setup.sh first."
    exit 1
fi

echo "Applying broken ConfigMap (missing DB_HOST)..."
kubectl apply -f k8s/configmap-broken.yaml

echo "Triggering rollout restart of orders-worker..."
kubectl rollout restart deployment/orders-worker -n "$NAMESPACE"

echo "Waiting 20 seconds for CrashLoopBackOff state to appear..."
sleep 20

kubectl get pods -n "$NAMESPACE" -l app=orders-worker
POD_NAME=$(kubectl get pods -n "$NAMESPACE" -l app=orders-worker --sort-by=.metadata.creationTimestamp -o jsonpath='{.items[-1].metadata.name}')

echo "Fetching previous container logs for ${POD_NAME}:"
kubectl logs -n "$NAMESPACE" "$POD_NAME" --previous || true

echo "=== [INCIDENT CONFIRMED] New pod is failing startup due to missing DB_HOST! ==="
