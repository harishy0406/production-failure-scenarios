# Root Cause Analysis: Kubernetes Pod CrashLoopBackOff

## 1. Failure Mechanism

`CrashLoopBackOff` is not an error by itself; it is `kubelet`'s backoff state when a container repeatedly exits or is killed shortly after starting:

1. `kubelet` pulls the image and starts PID 1 inside the pod.
2. The application entrypoint runs pre-flight validation and fails because `DB_HOST` is missing from `envFrom`.
3. The process exits with code `1` (`Error`).
4. `kubelet` restarts the container according to `restartPolicy: Always`, applying exponential backoff (`10s -> 20s -> 40s -> 80s -> 160s -> 300s`).
5. While waiting out the backoff timer, the pod status reports `CrashLoopBackOff`.

## 2. Why This Outage Happened

- **Unvalidated ConfigMap Replacement**: `kubectl apply -f configmap-broken.yaml` overwrote `orders-config` without checking required keys.
- **Blind Rolling Restart**: Because `Deployment` pods only read `ConfigMap` values on startup when injected via `envFrom`, the outage stayed hidden until the next pod restart or rollout.

## 3. Forensic Evidence

Inspecting pod status and previous container logs:

```bash
$ kubectl get pods -n crashloop-lab -l app=orders-worker
NAME                             READY   STATUS             RESTARTS      AGE
orders-worker-7c9d8f4b6c-x9k2m   0/1     CrashLoopBackOff   4 (42s ago)   3m

$ kubectl logs -n crashloop-lab orders-worker-7c9d8f4b6c-x9k2m --previous
[BOOT] Validating runtime environment...
[FATAL] Missing required DB_HOST environment variable!
```

`kubectl describe pod` confirms Exit Code `1` (rule out `137` OOMKill):

```text
    State:          Waiting
      Reason:       CrashLoopBackOff
    Last State:     Terminated
      Reason:       Error
      Exit Code:    1
```

## 4. Safe Remediation Path

1. **Check `Exit Code` and `--previous` logs** to distinguish app/config failures (`Exit Code 1`) from OOM kills (`Exit Code 137`).
2. **Inspect `ConfigMap/orders-config`** to identify the missing `DB_HOST` key.
3. **Re-apply the known-good `configmap.yaml`** and run `kubectl rollout restart deployment/orders-worker`.
4. **Watch `kubectl rollout status`** until `1/1` pods are `Ready`.
