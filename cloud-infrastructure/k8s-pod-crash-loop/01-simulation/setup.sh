#!/usr/bin/env bash
# Sandbox Setup: deploys crashloop-lab namespace, healthy ConfigMap, and orders-worker Deployment.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

NAMESPACE="crashloop-lab"

echo "=== [1/3] Checking Kubernetes cluster connectivity ==="
if ! kubectl cluster-info >/dev/null 2>&1; then
    echo "Error: No active Kubernetes cluster found. Start kind, minikube, or Docker Desktop K8s."
    exit 1
fi

echo "=== [2/3] Creating namespace and applying healthy manifests ==="
kubectl create namespace "$NAMESPACE" --dry-run=client -o yaml | kubectl apply -f -
kubectl apply -f k8s/configmap.yaml
kubectl apply -f k8s/deployment.yaml

echo "=== [3/3] Waiting for orders-worker rollout ==="
kubectl rollout status deployment/orders-worker -n "$NAMESPACE" --timeout=60s
kubectl get pods -n "$NAMESPACE" -l app=orders-worker

echo "Setup complete. Pod is Running and Ready."
