# Production Failure Scenarios

An open, hands-on engineering repository treating real-world IT production failures as complete, reproducible case studies.

**Philosophy:** *Understand the failure. Find the root cause. Restore the system. Automate the recovery. Prevent it from happening again.*

---

## 1. Repository Overview

In production incident response, engineers are often expected to diagnose and resolve critical outages under severe time pressure. `production-failure-scenarios` provides a practical laboratory for rehearsal, automated recovery engineering, and root cause analysis across modern IT stacks.

Each scenario follows the complete incident lifecycle:
```text
Failure Simulation -> Forensic RCA -> Recovery Solutions -> Validation -> Prevention
```

---

## 2. Failure Categories

| Category | Primary Focus | Reference / Key Scenarios |
|---|---|---|
| [database-failures/](./database-failures/) | Availability, replication, corruption, data loss | [Accidental DB Deletion](./database-failures/database-deletion/), [Disk-Full Crash](./database-failures/disk-full-crash/) |
| [server-failures/](./server-failures/) | OS stability, compute/memory exhaustion, storage | [Disk Space Exhaustion](./server-failures/disk-space-exhaustion/), [OOM Kill](./server-failures/oom-kill/), High CPU |
| [network-failures/](./network-failures/) | DNS, TLS expiry, firewall misconfigurations, routing | [TLS Certificate Expiry](./network-failures/tls-cert-expiry/), [DNS Failure](./network-failures/dns-resolution-failure/) |
| [application-failures/](./application-failures/) | Process crashes, API timeouts, memory leaks | [App Startup Crash](./application-failures/startup-crash/), [Upstream Timeout](./application-failures/api-timeout/) |
| [cloud-infrastructure/](./cloud-infrastructure/) | Containers, orchestrators, cloud storage | [Docker Crash Loop](./cloud-infrastructure/docker-container-crash-loop/), [Kubernetes Pod Failure](./cloud-infrastructure/k8s-pod-crash-loop/), [S3 Object Deletion](./cloud-infrastructure/s3-object-deletion/) |
| [security-incidents/](./security-incidents/) | Leaked credentials, misconfigured IAM, containment | [Leaked API Credential](./security-incidents/leaked-api-credential/), [Over-Permissive Roles](./security-incidents/over-permissive-sa/) |
| [monitoring-and-alerting/](./monitoring-and-alerting/) | Telemetry failures, broken alerting routes | [Alertmanager Black Hole](./monitoring-and-alerting/alertmanager-blackhole/), Telemetry Disk Full |

---

## 3. Scenario Directory Anatomy

Every scenario follows a standardized, modular structure:

```text
category-name/
└── scenario-slug/
    ├── README.md               # Overview, metadata, quick start
    ├── scenario.md             # Detailed incident narrative
    ├── architecture.md         # System topology and components
    ├── 01-simulation/          # Setup, failure injection, and teardown
    ├── 02-root-cause-analysis/ # Log evidence, timeline, root cause
    ├── 03-solutions/           # Manual runbooks & automated recovery scripts
    ├── 04-testing/             # Post-recovery health & data integrity tests
    ├── 05-prevention/          # Architectural guardrails & monitoring alerts
    └── screenshots/            # Visual artifacts and terminal captures
```

---

## 4. Shared Utilities

The [`shared-tools/`](./shared-tools/) directory provides reusable building blocks:
- **`shared-tools/monitoring/`**: Universal health checks and service ping probes.
- **`shared-tools/recovery-scripts/`**: Reusable recovery primitives and rollback automations.
- **`shared-tools/diagnostics/`**: Forensic log grabbers and system status analyzers.

---

## 5. Getting Started

### Prerequisites
- Docker and Docker Compose
- Bash or PowerShell
- Python 3.10+

### Running Your First Scenario
Explore the reference scenario:
```bash
cd database-failures/database-deletion
cat README.md
```

Follow the quick start commands documented in the scenario README to run the sandbox simulation.

---

## 6. Contribution & Templates

- Review the [Contribution Guide](./docs/contribution-guide.md) to understand the Definition of Done.
- Review the [Documentation Guide](./docs/documentation-guide.md) for formatting conventions.
- Use the [Scenario Template](./templates/scenario-template.md) when scaffolding a new scenario.
- Use the [Incident Report Template](./templates/incident-report-template.md) for postmortem writeups.

---

## 7. License

This project is licensed under the MIT License. See [LICENSE](./LICENSE) for details.
