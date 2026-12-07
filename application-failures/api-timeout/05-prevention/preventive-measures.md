# Preventive Measures: Avoiding Cascading API Timeouts

## 1. Never Leave HTTP Clients Without Timeouts

Every outbound HTTP, gRPC, or database client must set explicit **connect** and **read** timeouts. Never rely on library defaults (such as Python `urllib` / `requests`, which default to waiting indefinitely when `timeout` is omitted).

## 2. Isolate Worker Pools (Bulkheads)

Do not share a single thread pool between health checks, critical paths, and slow third-party integrations. Use dedicated connection pools or semaphores per downstream dependency so one stalled partner API cannot starve the rest of the service.

## 3. Add Circuit Breakers & Bounded Retries

- Trip a circuit breaker to `OPEN` after consecutive timeouts so callers fail fast in `< 5ms` instead of piling up blocked threads.
- Always pair retries with exponential backoff, jitter, and a **retry budget** (never retry blindly on a saturated downstream).

## 4. Monitor Upstream Latency & Thread Pool Saturation

Track `http_client_request_duration_seconds` and active worker saturation (see `timeout-alert-rules.yml`) to catch slow dependencies before worker queues fill up.
