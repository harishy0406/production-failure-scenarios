# Kubernetes Pod CrashLoopBackOff

| Metadata | Value |
|---|---|
| **Category** | `cloud-infrastructure` |
| **Severity** | P1 (High Impact) |
| **Target Stack** | Kubernetes (`kubectl`), `kind` / `minikube`, ConfigMaps, Python |
| **Failure Mode** | Missing required ConfigMap key causing container Exit 1 and `CrashLoopBackOff` |
| **Estimated Recovery Time** | 5-10 minutes |

## Overview

`CrashLoopBackOff` is one of the most common Kubernetes production failures. It means a container starts, exits with a non-zero status (or fails its `livenessProbe` repeatedly), and `kubelet` keeps restarting it with an exponential backoff delay (10s, 20s, 40s, up to 5 minutes).

This scenario reproduces a `CrashLoopBackOff` caused by a bad `ConfigMap` rollout that drops a required `DB_HOST` key, walks through `kubectl describe pod` and `kubectl logs --previous` forensics, restores the healthy `ConfigMap` (or rolls back the Deployment), and adds CI schema validation and Prometheus alerting.

## Directory Structure

```text
k8s-pod-crash-loop/
├── README.md
├── scenario.md
├── 01-simulation/
│   ├── k8s/
│   │   ├── configmap-broken.yaml
│   │   ├── configmap.yaml
│   │   └── deployment.yaml
│   ├── setup.sh
│   ├── reproduce-failure.sh
│   └── teardown.sh
├── 02-root-cause-analysis/
│   └── analysis.md
├── 03-solutions/
│   ├── manual-recovery/
│   │   └── runbook.md
│   ├── scripts/
│   │   └── inspect_pod_crash.sh
│   └── automated-recovery/
│       └── recover_k8s_crashloop.py
├── 04-testing/
│   ├── test-cases.md
│   └── validation.sh
└── 05-prevention/
    ├── preventive-measures.md
    └── k8s-crashloop-alerts.yml
```

## Quick Start

1. Deploy the healthy `orders-worker` Deployment and ConfigMap (requires a local `kind`, `minikube`, or Docker Desktop Kubernetes cluster):
   ```bash
   cd 01-simulation
   ./setup.sh
   ```
2. Apply the broken ConfigMap and roll the Deployment to trigger `CrashLoopBackOff`:
   ```bash
   ./reproduce-failure.sh
   ```
3. Run the automated recovery tool (dry-run first, then live):
   ```bash
   cd ../03-solutions/automated-recovery
   python3 recover_k8s_crashloop.py --dry-run
   python3 recover_k8s_crashloop.py
   ```
4. Validate pod readiness and `/healthz` response:
   ```bash
   cd ../../04-testing
   ./validation.sh
   ```
5. Tear down the Kubernetes resources:
   ```bash
   cd ../01-simulation
   ./teardown.sh
   ```
