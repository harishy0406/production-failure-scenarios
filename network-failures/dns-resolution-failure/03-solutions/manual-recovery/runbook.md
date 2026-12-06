# Manual Recovery Runbook: DNS Resolution Failure

## Prerequisites

- Docker CLI access on the simulation host.
- Access to `01-simulation/coredns/` configuration files.

---

## Step 1: Isolate DNS vs. Backend Service Health

Test direct IP connectivity to the backend (`172.28.0.20`) and compare it against DNS lookup (`api.internal.corp`):

```bash
docker exec scenario-dns-client curl -s -o /dev/null -w "Direct IP: %{http_code}\n" http://172.28.0.20
docker exec scenario-dns-client dig @172.28.0.10 api.internal.corp
```

If direct IP returns `200` while `dig` returns `SERVFAIL`, `NXDOMAIN`, or times out, the outage is isolated to CoreDNS.

## Step 2: Inspect CoreDNS Logs and Active `Corefile`

Check CoreDNS container logs for forwarding loops or plugin errors:

```bash
docker logs --tail 20 scenario-coredns
```

Inspect the active `Corefile` and compare against `Corefile.healthy`:

```bash
diff -u ../../01-simulation/coredns/Corefile.healthy ../../01-simulation/coredns/Corefile
```

## Step 3: Restore the Valid `Corefile`

Restore the authoritative `internal.corp` zone and valid upstream forwarders:

```bash
cp ../../01-simulation/coredns/Corefile.healthy ../../01-simulation/coredns/Corefile
```

## Step 4: Restart or Reload CoreDNS

Wait 2 seconds for the `reload` plugin or restart the container cleanly:

```bash
docker restart scenario-coredns
```

## Step 5: Verify DNS Resolution and End-to-End HTTP

Confirm `api.internal.corp` resolves to `172.28.0.20` and serves HTTP `200`:

```bash
docker exec scenario-dns-client dig +short @172.28.0.10 api.internal.corp
docker exec scenario-dns-client curl -sf -o /dev/null -w "DNS HTTP: %{http_code}\n" http://api.internal.corp
```
