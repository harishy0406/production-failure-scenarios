---
title: "Persistent Volume Detachment (Kubernetes CSI Failure)"
category: "cloud-infrastructure"
severity: "P2"
technologies: ["Kubernetes", "CSI", "kind/minikube", "Linux", "Bash", "Python"]
difficulty: "Intermediate"
estimated_time: "25m"
status: "Draft"
---

# Scenario: Persistent Volume Detachment (Kubernetes CSI Failure)

## 1. Summary
A Kubernetes workload pod loses access to its PersistentVolume when the underlying CSI driver fails to attach the volume to the node, or when a node reboot causes the volume attachment to be lost. The pod enters `ContainerCreating` or `CrashLoopBackOff` with events like `AttachVolume.MountDevice failed` or `FailedMount`. This scenario simulates a CSI driver communication failure with the storage backend, walks through `kubectl describe pod/pv/pvc` forensics, forces detachment/reattachment, and implements preventive measures (volume health monitoring, CSI driver health checks, multi-AZ storage topology).

## 2. Metadata
- **Category:** Cloud & Infrastructure
- **Severity:** P2 (Single workload data unavailability; recovery typically under 10 min)
- **Primary Tech:** Kubernetes, CSI driver, kind/minikube, Linux, Bash, Python
- **Estimated Time:** 25 minutes
- **Status:** Draft

## 3. Quick Start
Run these commands from this scenario directory:

1. **Start the sandbox environment (kind cluster with local-path CSI):**
   ```bash
   ./01-simulation/setup.sh
   ```

2. **Deploy workload with PVC:**
   ```bash
   ./01-simulation/deploy-workload.sh
   ```

3. **Trigger the PV detachment failure:**
   ```bash
   ./01-simulation/reproduce-failure.sh
   ```

4. **Investigate the root cause:**
   Follow diagnostic steps in `02-root-cause-analysis/analysis.md` using `kubectl describe`, `kubectl get events`, and CSI driver logs.

5. **Execute recovery:**
   Follow manual steps in `03-solutions/manual-recovery/runbook.md` or execute the automated recovery tool:
   ```bash
   python3 03-solutions/automated-recovery/recover_pv_detach.py
   ```

6. **Validate recovery:**
   ```bash
   ./04-testing/validation.sh
   ```

7. **Teardown the sandbox:**
   ```bash
   ./01-simulation/teardown.sh
   ```

## 4. Incident Impact
- **Blast Radius:** Single workload (or all workloads using affected StorageClass).
- **RTO:** 5-15 minutes (force detach + reattach + pod reschedule).
- **RPO:** Zero (data persists on volume; only attachment lost).

## 5. Recovery Approaches
- **Approach 1 (Manual - Force Detach/Reattach):** Use `kubectl patch pv` to remove `claimRef`, manually detach via cloud provider CLI, then reattach.
- **Approach 2 (Manual - Node Reboot + CSI Restart):** Cordon/drain node, reboot, restart CSI driver pods.
- **Approach 3 (Automated):** Run `recover_pv_detach.py` to detect stuck attachments, force cleanup, and trigger reattachment.

## 6. Prevention
- Enable CSI driver health monitoring (liveness/readiness probes).
- Use `VolumeAttachment` custom resource monitoring.
- Configure storage topology (multi-AZ) with `allowedTopologies`.
- Set `fsGroup` and proper `mountOptions` in StorageClass.
- Alert on `AttachVolume` / `MountVolume` failures via Prometheus.