# Preventive Measures: Avoiding DNS Resolution Outages

## 1. Enable the CoreDNS `loop` Plugin

Always include `loop` in your `Corefile` server blocks. It detects self-forwarding loops at startup and halts the bad pod immediately before a broken ConfigMap rolls out across every replica in a Deployment.

## 2. Pre-Deploy `Corefile` Linting in CI

Validate `Corefile` syntax and zone files in CI before merging ConfigMap changes:

```bash
coredns -conf Corefile -validate
named-checkzone internal.corp db.internal.corp
```

## 3. Enable NodeLocal DNSCache & Client Retries

- Deploy `NodeLocal DNSCache` in Kubernetes clusters so transient CoreDNS reloads do not drop UDP packets or overwhelm conntrack tables.
- Configure reasonable `ndots` and DNS negative-cache TTLs so internal lookups do not leak into upstream public resolvers.

## 4. Monitor `SERVFAIL` and `NXDOMAIN` Spikes

Export CoreDNS Prometheus metrics (`prometheus :9153` plugin) and alert immediately when `SERVFAIL` responses spike or `coredns_panics_total` increases (see `coredns-alert-rules.yml`).
