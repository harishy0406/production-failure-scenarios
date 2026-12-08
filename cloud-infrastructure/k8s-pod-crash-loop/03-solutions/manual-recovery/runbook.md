# Manual Recovery Runbook: Kubernetes Pod CrashLoopBackOff

## Prerequisites

- `kubectl` configured against the target cluster.
- Access to the `crashloop-lab` namespace and `01-simulation/k8s/` manifests.

---

## Step 1: Identify the Failing Pod and Exit Reason

List pods and inspect the failing pod's `Last State` and `Exit Code`:

```bash
kubectl get pods -n crashloop-lab -l app=orders-worker
kubectl describe pod -n crashloop-lab -l app=orders-worker | grep -A 8 "Last State"
```

Fetch logs from the previous terminated container instance:

```bash
POD_NAME=$(kubectl get pods -n crashloop-lab -l app=orders-worker --sort-by=.metadata.creationTimestamp -o jsonpath='{.items[-1].metadata.name}')
kubectl logs -n crashloop-lab "$POD_NAME" --previous
```

## Step 2: Inspect `ConfigMap/orders-config`

Check if required keys (`DB_HOST`, `APP_ENV`) are present:

```bash
kubectl get configmap orders-config -n crashloop-lab -o yaml
```

## Step 3: Restore the Valid ConfigMap

Re-apply the known-good `configmap.yaml`:

```bash
kubectl apply -f ../../01-simulation/k8s/configmap.yaml
```

## Step 4: Trigger a Rollout Restart

Restart the Deployment so new pods pick up the restored ConfigMap immediately without waiting out the exponential backoff timer:

```bash
kubectl rollout restart deployment/orders-worker -n crashloop-lab
kubectl rollout status deployment/orders-worker -n crashloop-lab --timeout=60s
```

## Step 5: Verify Ready Status

Confirm only healthy `1/1 Running` pods remain:

```bash
kubectl get pods -n crashloop-lab -l app=orders-worker
```
