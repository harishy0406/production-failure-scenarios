# Upstream Dependency Timeout

| Metadata | Value |
|---|---|
| **Category** | `application-failures` |
| **Severity** | P0 (Critical Outage) |
| **Target Stack** | Python HTTP Microservices, REST, Docker |
| **Failure Mode** | Unbounded upstream HTTP calls exhausting gateway worker threads |
| **Estimated Recovery Time** | 5-10 minutes |

## Overview

When a downstream service (such as a payment or inventory API) degrades and stops responding promptly, any upstream gateway calling it without strict connect/read timeouts will hold open sockets and worker threads indefinitely. Within seconds, the gateway's entire thread pool saturates, causing unrelated endpoints and health checks to stall or fail with `503`/`504`.

This scenario reproduces a cascading thread-pool exhaustion outage triggered by an un-timed REST call to a slow upstream dependency, and demonstrates recovery using strict client timeouts and a fail-fast circuit breaker.

## Directory Structure

```text
api-timeout/
├── README.md
├── scenario.md
├── 01-simulation/
│   ├── Dockerfile
│   ├── docker-compose.yml
│   ├── gateway.py
│   ├── upstream.py
│   ├── setup.sh
│   ├── reproduce-failure.sh
│   └── teardown.sh
├── 02-root-cause-analysis/
│   └── analysis.md
├── 03-solutions/
│   ├── manual-recovery/
│   │   └── runbook.md
│   ├── scripts/
│   │   └── check_latency.sh
│   └── automated-recovery/
│       └── recover_timeout.py
├── 04-testing/
│   ├── test-cases.md
│   └── validation.sh
└── 05-prevention/
    ├── preventive-measures.md
    └── timeout-alert-rules.yml
```

## Quick Start

1. Start the checkout gateway and mock payment upstream:
   ```bash
   cd 01-simulation
   ./setup.sh
   ```
2. Inject 12s latency into the upstream payment API and saturate the gateway:
   ```bash
   ./reproduce-failure.sh
   ```
3. Run the automated recovery tool (dry-run first, then live):
   ```bash
   cd ../03-solutions/automated-recovery
   python3 recover_timeout.py --dry-run
   python3 recover_timeout.py
   ```
4. Validate timeout enforcement, fast-fail behavior, and healthy recovery:
   ```bash
   cd ../../04-testing
   ./validation.sh
   ```
5. Tear down the sandbox:
   ```bash
   cd ../01-simulation
   ./teardown.sh
   ```
