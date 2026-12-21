# Over-Permissive Service Account

| Metadata | Value |
|---|---|
| **Category** | `security-incidents` |
| **Severity** | P1 (High Security Impact) |
| **Target Stack** | Kubernetes RBAC, `kubectl`, Python |
| **Failure Mode** | Workload ServiceAccount bound to wildcard `ClusterRole` (`*` verbs on `*` resources) |
| **Estimated Recovery Time** | 10-15 minutes |

## Overview

During rapid troubleshooting or initial deployment, engineers often attach broad permissions like `cluster-admin` or wildcard RBAC rules (`apiGroups: ["*"]`, `resources: ["*"]`, `verbs: ["*"]`) to a workload ServiceAccount to bypass permission errors. Once forgotten, any compromised pod or SSRF bug running under that ServiceAccount gains full read/write/delete control over secrets, pods, and cluster configuration.

This scenario reproduces an over-permissive Kubernetes ServiceAccount (`reporting-sa` bound to a wildcard `ClusterRole`), demonstrates auditing effective permissions with `kubectl auth can-i`, replaces the binding with a least-privilege namespaced `Role`, and verifies restricted access.

## Directory Structure

```text
over-permissive-sa/
├── README.md
├── scenario.md
├── 01-simulation/
│   ├── k8s/
│   │   ├── namespace.yaml
│   │   ├── serviceaccount.yaml
│   │   ├── role-overpermissive.yaml
│   │   ├── role-least-privilege.yaml
│   │   └── test-pod.yaml
│   ├── setup.sh
│   ├── reproduce-failure.sh
│   └── teardown.sh
├── 02-root-cause-analysis/
│   └── analysis.md
├── 03-solutions/
│   ├── manual-recovery/
│   │   └── runbook.md
│   ├── scripts/
│   │   └── audit_rbac.sh
│   └── automated-recovery/
│       └── recover_rbac.py
├── 04-testing/
│   ├── test-cases.md
│   └── validation.sh
└── 05-prevention/
    ├── preventive-measures.md
    └── rbac-alert-rules.yml
```

## Quick Start

1. Provision the `rbac-lab` namespace, `reporting-sa`, least-privilege `Role`, and test pod (requires a local `kind`, `minikube`, or Docker Desktop Kubernetes cluster):
   ```bash
   cd 01-simulation
   ./setup.sh
   ```
2. Apply the over-permissive wildcard `ClusterRole` and `ClusterRoleBinding`:
   ```bash
   ./reproduce-failure.sh
   ```
3. Audit and remediate with the automated recovery script (dry-run first, then live):
   ```bash
   cd ../03-solutions/automated-recovery
   python3 recover_rbac.py --dry-run
   python3 recover_rbac.py
   ```
4. Validate least-privilege boundaries:
   ```bash
   cd ../../04-testing
   ./validation.sh
   ```
5. Tear down the sandbox:
   ```bash
   cd ../01-simulation
   ./teardown.sh
   ```
