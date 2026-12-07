# Validation Test Cases: Upstream Dependency Timeout

| Test ID | Description | Expected Result |
|---|---|---|
| `TC-01` | Gateway and upstream containers running | Both containers are up and `/health` returns HTTP 200 |
| `TC-02` | Client timeout and circuit breaker enabled | `/status` shows `upstream_timeout_sec > 0` and `circuit_state != "disabled"` |
| `TC-03` | Bounded failure under slow upstream | When upstream delay is 6s, `/checkout` times out within ~2s (HTTP 504) instead of hanging |
| `TC-04` | Recovery under normal upstream latency | Resetting upstream delay to 0.05s restores HTTP 200 on `/checkout` |
