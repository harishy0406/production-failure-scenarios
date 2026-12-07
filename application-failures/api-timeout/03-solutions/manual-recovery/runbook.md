# Manual Recovery Runbook: Upstream Dependency Timeout

## Prerequisites

- Docker CLI and Docker Compose access.
- Network reachability to `checkout-gateway` (`8086`) and `upstream-payment` (`9001`).

---

## Step 1: Confirm Worker Pool Saturation and Upstream Latency

Check the gateway status endpoint and measure direct upstream latency:

```bash
curl -s http://localhost:8086/status
curl -s -o /dev/null -w "Upstream latency: %{time_total}s\n" -X POST http://localhost:9001/charge
```

If `upstream_timeout_sec` is `0.0` and `active_workers` equals `max_workers`, un-timed upstream calls are pinning all workers.

## Step 2: Enforce Client Timeout and Circuit Breaker on the Gateway

Redeploy `checkout-gateway` with a 2-second timeout and fail-fast circuit breaker:

```bash
cd ../../01-simulation
UPSTREAM_TIMEOUT_SEC=2.0 CIRCUIT_BREAKER_ENABLED=true docker compose up -d gateway
```

## Step 3: Restore Normal Upstream Latency

Once the downstream bottleneck (e.g., DB lock or slow dependency) is cleared, reset the simulated upstream delay to `0.05s`:

```bash
curl -sf -X POST http://localhost:9001/admin/delay \
    -H "Content-Type: application/json" \
    -d '{"delay_sec": 0.05}'
```

## Step 4: Verify Recovery

Check `/status` and run a live `/checkout` request:

```bash
curl -s http://localhost:8086/status
curl -sf -X POST http://localhost:8086/checkout
```
