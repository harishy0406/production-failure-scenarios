#!/usr/bin/env bash
# Sandbox Setup: starts LocalStack EC2 and kind cluster with worker nodes.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "=== [1/5] Starting LocalStack and kind cluster ==="
docker compose up -d

echo "=== [2/5] Waiting for LocalStack to be ready ==="
sleep 5
for _ in {1..30}; do
    if grep -q '"ec2": "running"' < <(curl -s http://localhost:4566/_localstack/health); then
        echo "LocalStack EC2 is ready"
        break
    fi
    sleep 1
done

echo "=== [3/5] Waiting for kind control plane ==="
sleep 10
for _ in {1..60}; do
    if grep -q "Ready" < <(docker exec vm-termination-kind-control kubectl get nodes --no-headers 2>/dev/null); then
        echo "Kind control plane is ready"
        break
    fi
    sleep 2
done

echo "=== [4/5] Waiting for worker nodes to join ==="
for _ in {1..60}; do
    READY_COUNT=$(docker exec vm-termination-kind-control kubectl get nodes --no-headers 2>/dev/null | grep -c "Ready" || echo 0)
    if [[ "$READY_COUNT" -ge 3 ]]; then
        echo "All 3 nodes (1 control + 2 workers) are ready"
        break
    fi
    sleep 2
done

echo "=== [5/5] Labeling worker nodes for spot simulation ==="
docker exec vm-termination-kind-control kubectl label node vm-termination-kind-worker1 node-type=spot --overwrite
docker exec vm-termination-kind-control kubectl label node vm-termination-kind-worker2 node-type=on-demand --overwrite

echo "=== Verifying cluster ==="
docker exec vm-termination-kind-control kubectl get nodes -L node-type

echo ""
echo "Sandbox environment ready."
echo "Run ./deploy-workload.sh to deploy test workloads."