# Root Cause Analysis: Upstream Dependency Timeout

## 1. Failure Mechanism

Synchronous HTTP clients without explicit socket timeouts default to waiting indefinitely (or until the OS TCP keepalive/retransmit timer expires, often minutes later). When a downstream dependency slows down:

1. Each incoming request consumes one worker thread/slot in the caller (`checkout-gateway`).
2. Because the caller blocks for 12+ seconds per request, the arrival rate exceeds the completion rate (`Little's Law`: `L = lambda * W`).
3. Within seconds, all 4 worker slots are blocked waiting on I/O, starving all subsequent requests (`503 Worker Pool Exhausted`).

## 2. Why This Outage Happened

Two missing resilience controls caused a localized slowdown in `upstream-payment` to cascade into a full gateway outage:
- **Missing Client Timeout**: `urllib.request.urlopen(..., timeout=None)` waited without bound.
- **No Circuit Breaker**: Even when every call to `upstream-payment` was timing out, the gateway kept sending new requests into the stalled upstream instead of failing fast.

## 3. Forensic Evidence

Checking gateway metrics/health and upstream latency during the outage:

```bash
# Gateway worker slots are completely saturated:
$ curl -s http://localhost:8086/status
{"active_workers": 4, "max_workers": 4, "upstream_timeout_sec": 0.0, "circuit_state": "disabled"}

# Upstream responds slowly (12s):
$ curl -s -w "time_total=%{time_total}s\n" -X POST http://localhost:9001/charge
{"status": "charged", "delay_sec": 12.0}
time_total=12.014s
```

Gateway logs show blocked workers:
```text
[GATEWAY] Calling upstream http://upstream:9000/charge (timeout=None)
[GATEWAY] Rejecting /checkout: 503 Worker Pool Exhausted (4/4 busy)
```

## 4. Safe Remediation Path

1. **Confirm upstream latency** directly against `upstream-payment` to separate network partition from slow dependency.
2. **Enforce a strict timeout** (`UPSTREAM_TIMEOUT_SEC=2.0`) on all outbound HTTP calls.
3. **Enable circuit breaking** (`CIRCUIT_BREAKER_ENABLED=true`) so repeated timeouts trip the breaker to `OPEN` and return `503` in `< 5ms`, freeing worker threads immediately.
4. **Resolve or reset** the upstream degradation and verify the circuit closes automatically.
