# Validation Test Cases: Kubernetes Pod CrashLoopBackOff

| Test ID | Description | Expected Result |
|---|---|---|
| `TC-01` | ConfigMap `orders-config` key validation | `DB_HOST` and `APP_ENV` keys are non-empty |
| `TC-02` | Deployment replica availability | `orders-worker` reports `1/1` available replicas |
| `TC-03` | Pod phase and container readiness | Pod phase is `Running`, container `ready` is `true`, and `restartCount` is `0` |
| `TC-04` | Health probe endpoint check | `kubectl exec` curl/python check to `:8080/healthz` returns `{"status":"ok"}` |
