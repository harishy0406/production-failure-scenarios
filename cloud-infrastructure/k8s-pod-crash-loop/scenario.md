# Incident Narrative: Kubernetes Pod CrashLoopBackOff

## Context

The `orders-worker` Deployment runs in the `default` namespace (or `crashloop-lab` namespace) and consumes environment variables from `ConfigMap/orders-config` via `envFrom`. At startup, the container validates that `DB_HOST` and `APP_ENV` are present before binding port 8080 for `/healthz` probes.

## Incident Timeline

- **13:15 UTC**: A ConfigMap update is applied to `orders-config` to tune log verbosity, accidentally omitting the `DB_HOST` key.
- **13:16 UTC**: A rolling restart of `orders-worker` creates new ReplicaSet pods.
- **13:16 UTC**: Each new pod starts, checks `os.environ.get("DB_HOST")`, logs `FATAL: missing required DB_HOST environment variable`, and exits with code `1`.
- **13:17 UTC**: `kubelet` restarts the pod, sees it exit `1` again, and transitions the pod status to `CrashLoopBackOff`.
- **13:18 UTC**: Service endpoints drop as old pods terminate or fail readiness, causing upstream `503` errors.

## Observed Symptoms

1. `kubectl get pods` shows `READY 0/1` and `STATUS CrashLoopBackOff` with climbing `RESTARTS`.
2. `kubectl describe pod` shows `Last State: Terminated (Reason: Error, Exit Code: 1)` and `Back-off restarting failed container`.
3. `kubectl logs <pod> --previous` prints `FATAL: missing required DB_HOST environment variable`.

## Recovery Goal

Inspect the terminated container logs and ConfigMap keys, restore `orders-config` from `configmap.yaml`, trigger a rollout restart of `orders-worker`, and verify all pods reach `Running` and `1/1 Ready`.
