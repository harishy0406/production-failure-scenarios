# Root Cause Analysis: Over-Permissive Service Account

## 1. Failure Mechanism

Kubernetes RBAC evaluates permissions additively: if a ServiceAccount is bound to both a narrow `Role` and a broad `ClusterRole`, the ServiceAccount receives the union of all allowed verbs and resources.

When `reporting-sa` is bound to `reporting-admin-role` with `apiGroups: ["*"]`, `resources: ["*"]`, and `verbs: ["*"]`:
1. The ServiceAccount gains unrestricted access across every namespace, including `secrets`, `roles`, and `clusterrolebindings`.
2. Because `automountServiceAccountToken` defaults to `true`, every pod using `reporting-sa` receives a live bearer token with those privileges on disk.
3. Any remote code execution, SSRF, or accidental script bug inside the pod immediately becomes a full cluster compromise.

## 2. Why This Incident Happened

- **Hotfix Shortcut**: An engineer bypassed `Forbidden` errors with wildcard verbs/resources instead of checking which specific resource and verb the workload needed.
- **No RBAC Admission Policy**: Nothing in the cluster or CI pipeline blocked workload ServiceAccounts from binding wildcard `ClusterRole` objects.
- **No Audit Alerting**: Changes to `ClusterRoleBindings` granting `*` privileges did not trigger a security alert.

## 3. Forensic Evidence

Checking effective permissions via `kubectl auth can-i`:

```bash
$ kubectl auth can-i get secrets -n kube-system \
    --as=system:serviceaccount:rbac-lab:reporting-sa
yes

$ kubectl auth can-i delete pods -n rbac-lab \
    --as=system:serviceaccount:rbac-lab:reporting-sa
yes

$ kubectl auth can-i '*' '*' --all-namespaces \
    --as=system:serviceaccount:rbac-lab:reporting-sa
yes
```

Inspecting the offending binding:

```bash
$ kubectl describe clusterrolebinding reporting-overpermissive-binding
Name:         reporting-overpermissive-binding
Role:
  Kind:  ClusterRole
  Name:  reporting-admin-role
Subjects:
  Kind            Name          Namespace
  ----            ----          ---------
  ServiceAccount  reporting-sa  rbac-lab
```

## 4. Safe Remediation Path

1. **Audit current permissions** using `audit_rbac.sh` or `kubectl auth can-i --list`.
2. **Apply least-privilege `Role` and `RoleBinding`** scoped strictly to `rbac-lab` (`get`, `list` on `configmaps` and `pods`).
3. **Delete the wildcard `ClusterRoleBinding` and `ClusterRole`** so additive RBAC grants are revoked immediately (no pod restart required for RBAC revocation).
4. **Verify boundaries** with negative checks (`get secrets`, `delete pods`, `* *` must all return `no`) and positive checks (`get configmaps`, `list pods` in `rbac-lab` must return `yes`).
5. **Disable token automount** on pods that do not call the Kubernetes API.
