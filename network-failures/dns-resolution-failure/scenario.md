# Incident Narrative: DNS Resolution Failure

## Context

An internal platform cluster runs CoreDNS as the primary resolver for the `internal.corp` zone. Application workers connect to `http://api.internal.corp` to submit billing and order events. During a routine ConfigMap/Corefile update to adjust upstream forwarding, an engineer removes the `internal.corp` zone block and accidentally sets `forward . 127.0.0.1:53`.

## Incident Timeline

- **11:02 UTC**: The updated `Corefile` is rolled out and CoreDNS hot-reloads the configuration.
- **11:02 UTC**: Queries for `api.internal.corp` no longer match an authoritative `file` zone. CoreDNS forwards them to `127.0.0.1:53` (itself), triggering a DNS forwarding loop.
- **11:03 UTC**: CoreDNS's `loop` plugin detects the self-forwarding loop or returns `SERVFAIL` / connection refused to callers.
- **11:04 UTC**: All application workers begin logging `Temporary failure in name resolution` and `Could not resolve host: api.internal.corp`.
- **11:06 UTC**: Error rates jump to 100% even though the backend `api` service itself is completely healthy and reachable by IP (`172.28.0.20`).

## Observed Symptoms

1. `curl http://api.internal.corp` fails immediately with `Could not resolve host`.
2. `dig @172.28.0.10 api.internal.corp` returns `SERVFAIL` (or times out / `NXDOMAIN`).
3. Direct IP access (`curl http://172.28.0.20`) succeeds with HTTP 200, confirming the backend is healthy and the outage is strictly in name resolution.
4. CoreDNS container logs show forwarding loop errors or `SERVFAIL` responses.

## Recovery Goal

Isolate the failure to CoreDNS using direct IP vs. DNS checks, restore the valid `Corefile` containing the `internal.corp` zone definition, reload or restart CoreDNS, and verify `api.internal.corp` resolves to `172.28.0.20` and serves HTTP 200.
