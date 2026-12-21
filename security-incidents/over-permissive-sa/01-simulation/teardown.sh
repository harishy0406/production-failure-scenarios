#!/usr/bin/env bash
# Sandbox Teardown: removes wildcard RBAC objects and the rbac-lab namespace.
set -euo pipefail

echo "Tearing down over-permissive ServiceAccount simulation..."
kubectl delete clusterrolebinding reporting-overpermissive-binding --ignore-not-found=true
kubectl delete clusterrole reporting-admin-role --ignore-not-found=true
kubectl delete namespace rbac-lab --ignore-not-found=true

echo "Teardown complete."
