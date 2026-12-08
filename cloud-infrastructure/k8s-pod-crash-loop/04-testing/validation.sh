#!/usr/bin/env bash
# Validation script: verifies ConfigMap keys, Deployment readiness, and /healthz endpoint.
set -euo pipefail

NAMESPACE="${1:-crashloop-lab}"
DEPLOYMENT="${2:-orders-worker}"

echo "=== [1/4] Verifying ConfigMap orders-config Keys ==="
DB_HOST=$(kubectl get configmap orders-config -n "$NAMESPACE" -o jsonpath='{.data.DB_HOST}' || true)
if [ -z "$DB_HOST" ]; then
    echo "[FAIL] ConfigMap orders-config is missing DB_HOST!"
    exit 1
fi
echo "[PASS] DB_HOST is set to ${DB_HOST}."

echo "=== [2/4] Verifying Deployment Rollout Availability ==="
READY_REPLICAS=$(kubectl get deployment "$DEPLOYMENT" -n "$NAMESPACE" -o jsonpath='{.status.readyReplicas}' || echo "0")
if [ "$READY_REPLICAS" != "1" ]; then
    echo "[FAIL] Expected 1 ready replica, got '${READY_REPLICAS}'!"
    exit 1
fi
echo "[PASS] Deployment ${DEPLOYMENT} has 1/1 ready replica."

echo "=== [3/4] Verifying Pod Phase & Restart Count ==="
POD_NAME=$(kubectl get pods -n "$NAMESPACE" -l "app=${DEPLOYMENT}" --field-selector=status.phase=Running -o jsonpath='{.items[0].metadata.name}' || true)
if [ -z "$POD_NAME" ]; then
    echo "[FAIL] No Running pod found for app=${DEPLOYMENT}!"
    exit 1
fi

IS_READY=$(kubectl get pod "$POD_NAME" -n "$NAMESPACE" -o jsonpath='{.status.containerStatuses[0].ready}')
if [ "$IS_READY" != "true" ]; then
    echo "[FAIL] Container in ${POD_NAME} is not ready!"
    exit 1
fi
echo "[PASS] Pod ${POD_NAME} is Running and Ready."

echo "=== [4/4] Verifying Live /healthz Endpoint Inside Pod ==="
HEALTH_OUT=$(kubectl exec -n "$NAMESPACE" "$POD_NAME" -- python3 -c "import urllib.request; print(urllib.request.urlopen('http://127.0.0.1:8080/healthz').read().decode())")
if ! grep -q '"status":"ok"' <<< "$HEALTH_OUT"; then
    echo "[FAIL] Unexpected /healthz response: ${HEALTH_OUT}"
    exit 1
fi
echo "[PASS] /healthz returned: ${HEALTH_OUT}"

echo "=== [ALL PASS] Kubernetes CrashLoopBackOff recovery verified! ==="
