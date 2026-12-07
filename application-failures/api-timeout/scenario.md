# Incident Narrative: Upstream Dependency Timeout

## Context

A checkout gateway service (`checkout-gateway`) handles customer orders by calling an internal payment service (`upstream-payment`) over REST. The gateway runs with a fixed worker semaphore of 4 concurrent slots. In the current release, the HTTP client call to `upstream-payment` has no timeout (`UPSTREAM_TIMEOUT_SEC=0`, meaning wait forever) and no circuit breaker.

## Incident Timeline

- **16:00 UTC**: `upstream-payment` experiences database lock contention, pushing `/charge` response times from 50ms to 12 seconds.
- **16:01 UTC**: Four concurrent `/checkout` requests arrive at `checkout-gateway`. All 4 worker slots block waiting on `upstream-payment`.
- **16:01 UTC**: Incoming `/checkout` requests #5 through #20 immediately hit `503 Worker Pool Exhausted` because no worker slots are free.
- **16:02 UTC**: Load balancer health probes begin timing out or failing, pulling `checkout-gateway` instances out of rotation and causing a site-wide outage.

## Observed Symptoms

1. `POST /checkout` hangs for 12+ seconds or immediately returns `503 Worker Pool Exhausted`.
2. `checkout-gateway` CPU and memory remain low, yet throughput drops to near zero.
3. Container logs show `active_workers=4/4` pinned while `upstream-payment` requests sit open.

## Recovery Goal

Enforce a strict client timeout (`UPSTREAM_TIMEOUT_SEC=2.0`) and enable the fail-fast circuit breaker (`CIRCUIT_BREAKER_ENABLED=true`) on `checkout-gateway` so degraded upstream calls fail quickly without starving the worker pool, then restore normal upstream latency.
