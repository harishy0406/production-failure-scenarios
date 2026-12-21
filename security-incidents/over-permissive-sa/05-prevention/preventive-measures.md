# Preventive Measures: Avoiding Over-Permissive Service Accounts

## 1. Disable Automatic Token Mounting by Default

Workloads that do not talk to the Kubernetes API should never have a ServiceAccount token mounted into their filesystem:

```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: web-frontend-sa
automountServiceAccountToken: false
```

## 2. Prefer Namespaced `Role` Over `ClusterRole`

Always start with a namespaced `Role` and `RoleBinding`. Grant only the exact `apiGroups`, `resources`, and `verbs` required by the application. Avoid `*` in `verbs`, `resources`, or `apiGroups`.

## 3. Enforce Admission Policies Against Wildcard Bindings

Use Kyverno or OPA Gatekeeper to reject any `ClusterRole` or `Role` containing wildcard verbs/resources or any `ClusterRoleBinding` attaching `cluster-admin` to a non-system `ServiceAccount`.

## 4. Audit RBAC Changes Continuously

Stream Kubernetes API audit logs and alert on `ClusterRoleBinding` / `RoleBinding` creations or updates targeting `cluster-admin` or wildcard roles (see `rbac-alert-rules.yml`).
