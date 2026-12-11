---
title: "Cloud VM/Node Termination (Spot Interruption or Maintenance)"
category: "cloud-infrastructure"
severity: "P1"
technologies: ["AWS EC2", "LocalStack", "Python", "Bash", "Docker", "Kubernetes"]
difficulty: "Intermediate"
estimated_time: "25m"
status: "Draft"
---

# Scenario: Cloud VM/Node Termination (Spot Interruption or Maintenance)

## 1. Summary
A cloud virtual machine (EC2 instance) or Kubernetes worker node is unexpectedly terminated due to spot instance interruption, scheduled maintenance, or hardware failure. Workloads running on the node are abruptly stopped, causing application downtime, potential data loss for non-persistent workloads, and increased load on remaining nodes.

This scenario covers detecting node termination via cloud provider metadata service and Kubernetes events, gracefully draining workloads, implementing spot interruption handlers, and preventive measures (instance diversification, PDBs, graceful shutdown hooks).

## 2. Metadata
- **Category:** Cloud & Infrastructure
- **Severity:** P1 (Service disruption; potential data loss for stateful workloads)
- **Primary Tech:** AWS EC2, LocalStack (local simulation), Python boto3, Bash, Docker, Kubernetes
- **Estimated Time:** 25 minutes
- **Status:** Draft

## 3. Quick Start
Run these commands from this scenario directory:

1. **Start the sandbox environment (LocalStack EC2 + kind cluster):**
   ```bash
   ./01-simulation/setup.sh
   ```

2. **Deploy test workload to the cluster:**
   ```bash
   ./01-simulation/deploy-workload.sh
   ```

3. **Trigger the node termination failure:**
   ```bash
   ./01-simulation/reproduce-failure.sh
   ```

4. **Investigate the root cause:**
   Follow diagnostic steps in `02-root-cause-analysis/analysis.md` using AWS CLI and kubectl.

5. **Execute recovery:**
   Follow manual steps in `03-solutions/manual-recovery/runbook.md` or execute the automated recovery tool:
   ```bash
   python3 03-solutions/automated-recovery/recover_node_termination.py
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
- **Blast Radius:** All pods scheduled on the terminated node. Stateful workloads without proper PV handling may lose data.
- **RTO:** 2-10 minutes depending on pod rescheduling time and PV reattachment.
- **RPO:** Zero for stateless workloads with proper replication; potential data loss for stateful workloads without synchronous replication.

## 5. Recovery Approaches
- **Approach 1 (Manual - Kubernetes Native):** Cordon/drain remaining nodes, verify pod rescheduling, reattach PVs.
- **Approach 2 (Manual - Cloud Provider):** Launch replacement instance, rejoin cluster, verify capacity.
- **Approach 3 (Automated):** Run `recover_node_termination.py` to detect termination, trigger pod eviction, verify rescheduling on healthy nodes.

## 6. Prevention
- Use **Spot Instance Interruption Notices** (2-minute warning) with graceful shutdown handlers.
- Configure **Pod Disruption Budgets (PDBs)** for critical deployments.
- Enable **Node Auto-Repair** and **Node Auto-Provisioning** in managed Kubernetes.
- Distribute workloads across **multiple instance types and availability zones**.
- Implement **graceful termination hooks** (preStop, SIGTERM handling) in applications.
- Use **On-Demand capacity reservations** or **Savings Plans** for critical baseline capacity.