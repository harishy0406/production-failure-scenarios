#!/usr/bin/env bash
# Sandbox Setup: creates kind cluster with local-path CSI provisioner.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

CLUSTER_NAME="pv-detachment-test"

echo "=== [1/4] Creating kind cluster ==="
if grep -q "^${CLUSTER_NAME}$" < <(kind get clusters); then
    echo "Cluster ${CLUSTER_NAME} already exists"
else
    cat > /tmp/kind-config.yaml << 'EOF'
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
nodes:
  - role: control-plane
    extraPortMappings:
      - containerPort: 30080
        hostPort: 30080
  - role: worker
    labels:
      node-type: storage
  - role: worker
    labels:
      node-type: compute
EOF
    kind create cluster --name "${CLUSTER_NAME}" --config /tmp/kind-config.yaml
fi

echo "=== [2/4] Installing local-path CSI provisioner ==="
kubectl apply -f https://raw.githubusercontent.com/rancher/local-path-provisioner/v0.0.26/deploy/local-path-storage.yaml

echo "=== [3/4] Waiting for CSI driver to be ready ==="
kubectl wait --for=condition=ready pod -l app=local-path-provisioner -n local-path-storage --timeout=120s

echo "=== [4/4] Verifying StorageClass ==="
kubectl get storageclass local-path

echo ""
echo "Sandbox ready. Run ./deploy-workload.sh to deploy the test workload."