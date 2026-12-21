# Manual Recovery Runbook: Over-Permissive Service Account

## Prerequisites

- `kubectl` cluster-admin access to audit and modify RBAC resources.
- Access to `01-simulation/k8s/role-least-privilege.yaml`.

---

## Step 1: Audit Effective Permissions

Check what `reporting-sa` is currently allowed to do:

```bash
SA="system:serviceaccount:rbac-lab:reporting-sa"
kubectl auth can-i --list --as="$SA" -n rbac-lab
kubectl auth can-i get secrets -n kube-system --as="$SA"
kubectl auth can-i delete pods --all-namespaces --as="$SA"
```

## Step 2: Locate the Offending ClusterRoleBinding

Find bindings referencing `reporting-sa`:

```bash
kubectl get clusterrolebindings -o jsonpath='{range .items[*]}{.metadata.name}{" -> "}{.roleRef.name}{" : "}{.subjects[*].name}{"\n"}{end}' | grep reporting-sa
```

Inspect `reporting-admin-role` to confirm wildcard grants (`*`).

## Step 3: Ensure Least-Privilege Role and RoleBinding Are Applied

Before revoking the broad binding (to avoid breaking the running workload), ensure the narrow namespaced `Role` and `RoleBinding` exist:

```bash
kubectl apply -f ../../01-simulation/k8s/role-least-privilege.yaml
```

## Step 4: Revoke the Wildcard ClusterRoleBinding and ClusterRole

Kubernetes enforces RBAC revocation immediately with no pod restart required:

```bash
kubectl delete clusterrolebinding reporting-overpermissive-binding --ignore-not-found=true
kubectl delete clusterrole reporting-admin-role --ignore-not-found=true
```

## Step 5: Verify Least-Privilege Boundaries

Confirm required reads still work while privileged actions are denied:

```bash
SA="system:serviceaccount:rbac-lab:reporting-sa"
kubectl auth can-i get configmaps -n rbac-lab --as="$SA"     # expect: yes
kubectl auth can-i list pods -n rbac-lab --as="$SA"          # expect: yes
kubectl auth can-i get secrets -n kube-system --as="$SA"     # expect: no
kubectl auth can-i delete pods --all-namespaces --as="$SA"   # expect: no
```
