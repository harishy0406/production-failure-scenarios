# DNS Resolution Failure

| Metadata | Value |
|---|---|
| **Category** | `network-failures` |
| **Severity** | P1 (High Impact) |
| **Target Stack** | CoreDNS, DNS (UDP/TCP 53), Docker, Python |
| **Failure Mode** | Corefile misconfiguration causing `SERVFAIL` / forwarding loop on internal service lookup |
| **Estimated Recovery Time** | 5-10 minutes |

## Overview

Internal microservices depend on DNS to resolve service endpoints (`api.internal.corp`) before opening TCP connections. When CoreDNS is deployed with a broken `Corefile` (such as a missing authoritative zone block or a self-referencing `forward . 127.0.0.1:53` loop), DNS lookups fail with `SERVFAIL` or `NXDOMAIN`, causing cascading timeouts across every dependent service.

This scenario reproduces a CoreDNS configuration outage in Docker, walks through forensic DNS diagnosis (`dig` / `nslookup` and CoreDNS logs), restores the valid `Corefile`, and adds automated validation and Prometheus alerting.

## Directory Structure

```text
dns-resolution-failure/
├── README.md
├── scenario.md
├── 01-simulation/
│   ├── coredns/
│   │   ├── Corefile
│   │   ├── Corefile.broken
│   │   ├── Corefile.healthy
│   │   └── db.internal.corp
│   ├── docker-compose.yml
│   ├── setup.sh
│   ├── reproduce-failure.sh
│   └── teardown.sh
├── 02-root-cause-analysis/
│   └── analysis.md
├── 03-solutions/
│   ├── manual-recovery/
│   │   └── runbook.md
│   ├── scripts/
│   │   └── check_dns.sh
│   └── automated-recovery/
│       └── recover_coredns.py
├── 04-testing/
│   ├── test-cases.md
│   └── validation.sh
└── 05-prevention/
    ├── preventive-measures.md
    └── coredns-alert-rules.yml
```

## Quick Start

1. Start CoreDNS, the internal backend, and the diagnostic client:
   ```bash
   cd 01-simulation
   ./setup.sh
   ```
2. Inject the broken CoreDNS configuration:
   ```bash
   ./reproduce-failure.sh
   ```
3. Run the automated recovery tool (dry-run first, then live):
   ```bash
   cd ../03-solutions/automated-recovery
   python3 recover_coredns.py --dry-run
   python3 recover_coredns.py
   ```
4. Validate DNS resolution and end-to-end HTTP connectivity:
   ```bash
   cd ../../04-testing
   ./validation.sh
   ```
5. Tear down the sandbox:
   ```bash
   cd ../01-simulation
   ./teardown.sh
   ```
