# Incident Narrative: Over-Permissive Service Account

## Context

A reporting microservice runs in the `rbac-lab` namespace under ServiceAccount `reporting-sa`. All the service actually needs is read-only access to `configmaps` and `pods` inside `rbac-lab`.

## Incident Timeline

- **10:05 UTC**: During an urgent release fix, an engineer hits a `Forbidden` error when the pod tries to read a ConfigMap.
- **10:08 UTC**: To unblock the rollout quickly, the engineer applies a wildcard `ClusterRole` (`reporting-admin-role`) with `apiGroups: ["*"]`, `resources: ["*"]`, `verbs: ["*"]` and binds it to `reporting-sa` via a `ClusterRoleBinding`.
- **10:09 UTC**: The rollout succeeds, and nobody removes the temporary cluster-wide grant.
- **10:42 UTC**: A routine security posture scan flags `system:serviceaccount:rbac-lab:reporting-sa` as having full cluster-admin equivalent privileges, including reading all `secrets` across namespaces and deleting deployments.

## Observed Symptoms

1. `kubectl auth can-i --as=system:serviceaccount:rbac-lab:reporting-sa get secrets -n kube-system` returns `yes`.
2. `kubectl auth can-i --as=system:serviceaccount:rbac-lab:reporting-sa delete pods --all-namespaces` returns `yes`.
3. `kubectl get clusterrolebinding reporting-overpermissive-binding` confirms a wildcard `ClusterRole` is bound directly to the workload ServiceAccount.
4. The pod's mounted token (`/var/run/secrets/kubernetes.io/serviceaccount/token`) can escalate across the entire cluster if leaked.

## Recovery Goal

Remove the wildcard `ClusterRoleBinding` and `ClusterRole`, enforce a namespaced least-privilege `Role` (`reporting-reader-role`) allowing only `get`/`list` on `configmaps` and `pods` in `rbac-lab`, and confirm all privileged `can-i` checks return `no`.
