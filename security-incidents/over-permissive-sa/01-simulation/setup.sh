#!/usr/bin/env bash
# Sandbox Setup: provisions rbac-lab namespace, reporting-sa, least-privilege Role, and test pod.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "=== [1/3] Checking Kubernetes cluster connectivity ==="
if ! kubectl cluster-info >/dev/null 2>&1; then
    echo "Error: No active Kubernetes cluster found. Start kind, minikube, or Docker Desktop K8s."
    exit 1
fi

echo "=== [2/3] Applying namespace, ServiceAccount, least-privilege Role, and test pod ==="
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/serviceaccount.yaml
kubectl apply -f k8s/role-least-privilege.yaml
kubectl apply -f k8s/test-pod.yaml

echo "=== [3/3] Checking baseline least-privilege permissions ==="
SA="system:serviceaccount:rbac-lab:reporting-sa"
echo "get configmaps in rbac-lab: $(kubectl auth can-i get configmaps -n rbac-lab --as="$SA" || true)"
echo "get secrets in kube-system: $(kubectl auth can-i get secrets -n kube-system --as="$SA" || true)"

echo "Setup complete. reporting-sa has least-privilege access."
