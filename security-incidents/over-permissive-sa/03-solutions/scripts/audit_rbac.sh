#!/usr/bin/env bash
# Diagnostic helper: audits effective RBAC permissions for a ServiceAccount.
set -euo pipefail

NAMESPACE="${1:-rbac-lab}"
SA_NAME="${2:-reporting-sa}"
SA="system:serviceaccount:${NAMESPACE}:${SA_NAME}"

echo "=== [1/3] Effective Permissions Check for ${SA} ==="
for check in \
    "get configmaps -n ${NAMESPACE}" \
    "list pods -n ${NAMESPACE}" \
    "get secrets -n kube-system" \
    "delete pods --all-namespaces"; do
    # shellcheck disable=SC2086
    RESULT=$(kubectl auth can-i $check --as="$SA" 2>/dev/null || echo "no")
    echo "  can-i ${check}: ${RESULT}"
done

echo "=== [2/3] ClusterRoleBindings Referencing ${SA_NAME} ==="
kubectl get clusterrolebindings -o jsonpath='{range .items[*]}{.metadata.name}{" -> "}{.roleRef.name}{" : "}{.subjects[*].name}{"\n"}{end}' \
    | grep -F "$SA_NAME" || echo "  (none)"

echo "=== [3/3] RoleBindings in ${NAMESPACE} ==="
kubectl get rolebindings -n "$NAMESPACE" || true
