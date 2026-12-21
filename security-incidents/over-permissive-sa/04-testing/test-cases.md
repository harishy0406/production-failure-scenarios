# Validation Test Cases: Over-Permissive Service Account

| Test ID | Description | Expected Result |
|---|---|---|
| `TC-01` | Required read access to `configmaps` in `rbac-lab` | `kubectl auth can-i get configmaps -n rbac-lab --as=SA` returns `yes` |
| `TC-02` | Required list access to `pods` in `rbac-lab` | `kubectl auth can-i list pods -n rbac-lab --as=SA` returns `yes` |
| `TC-03` | Denied secret access across cluster | `kubectl auth can-i get secrets -n kube-system --as=SA` returns `no` |
| `TC-04` | Denied destructive access across namespaces | `kubectl auth can-i delete pods --all-namespaces --as=SA` returns `no` |
| `TC-05` | Wildcard binding removed | `ClusterRoleBinding/reporting-overpermissive-binding` does not exist |
