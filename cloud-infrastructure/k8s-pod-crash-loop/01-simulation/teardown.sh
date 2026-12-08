#!/usr/bin/env bash
# Sandbox Teardown: deletes the crashloop-lab namespace and all resources inside it.
set -euo pipefail

echo "Tearing down crashloop-lab namespace..."
kubectl delete namespace crashloop-lab --ignore-not-found=true

echo "Teardown complete."
