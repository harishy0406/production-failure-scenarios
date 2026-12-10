#!/usr/bin/env bash
# Teardown: deletes kind cluster.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

CLUSTER_NAME="pv-detachment-test"

echo "=== Deleting kind cluster ==="
kind delete cluster --name "${CLUSTER_NAME}"

echo "=== Cleaning up temporary files ==="
rm -f /tmp/kind-config.yaml /tmp/postgres-statefulset.yaml

echo "Teardown complete."