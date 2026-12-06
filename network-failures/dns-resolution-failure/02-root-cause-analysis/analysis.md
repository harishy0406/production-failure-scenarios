# Root Cause Analysis: CoreDNS Resolution Failure

## 1. Failure Mechanism

DNS is the first dependency in almost every service-to-service network call. When an authoritative or forwarding DNS server misroutes queries:
1. Clients send `A`/`AAAA` queries over UDP port 53 to CoreDNS (`172.28.0.10`).
2. Because the `internal.corp` server block was dropped from `Corefile`, queries fall through to the catch-all `.` block.
3. The catch-all block contains `forward . 127.0.0.1:53`, which sends the query back to CoreDNS's own loopback socket.
4. CoreDNS either hits the `loop` plugin panic/halt or exhausts upstream retries and returns `SERVFAIL` to the client.

## 2. Why This Outage Happened

Two gaps allowed the bad config to reach production:
- **Missing Pre-Deploy Config Validation**: `Corefile` was edited without running `coredns -conf Corefile -validate` or testing `dig` against a staging instance.
- **No Authoritative Zone Guardrail**: Removing the `internal.corp` block silently routed internal domains into the external forwarder.

## 3. Forensic Evidence

Comparing DNS resolution against direct IP connectivity immediately isolates the layer:

```bash
# DNS lookup fails:
$ docker exec scenario-dns-client nslookup api.internal.corp 172.28.0.10
Server:         172.28.0.10
Address:        172.28.0.10:53
** server can't find api.internal.corp: SERVFAIL

# Direct IP check succeeds:
$ docker exec scenario-dns-client curl -s -o /dev/null -w "%{http_code}\n" http://172.28.0.20
200
```

CoreDNS logs show the forwarding loop or `SERVFAIL` trace:

```text
[ERROR] plugin/errors: 2 api.internal.corp. A: read udp 127.0.0.1:xxxxx->127.0.0.1:53: i/o timeout
[INFO] 172.28.0.30:xxxxx - 12345 "A IN api.internal.corp. udp 35 false 512" SERVFAIL qr,rd,ra 35 2.001s
```

## 4. Safe Remediation Path

1. **Verify backend health by IP** (`172.28.0.20`) to confirm the outage is DNS-only.
2. **Diff `Corefile`** against the last known good configuration (`Corefile.healthy`).
3. **Restore `Corefile`** with the `internal.corp` zone pointing to `/etc/coredns/db.internal.corp` and remove the `127.0.0.1:53` self-forward.
4. **Reload or restart CoreDNS** and verify `api.internal.corp` resolves to `172.28.0.20`.
