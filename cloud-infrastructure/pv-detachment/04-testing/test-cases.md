# Test Cases: PV Detachment Recovery

## Test Case 1: Stuck VolumeAttachment Recovery

**Setup**: kind cluster with local-path CSI, PostgreSQL StatefulSet with PVC.

**Steps**:
1. Run `./01-simulation/setup.sh`
2. Run `./01-simulation/deploy-workload.sh`
3. Verify pod is `Running`
4. Run `./01-simulation/reproduce-failure.sh`
5. Verify pod stuck in `ContainerCreating` with `FailedAttachVolume`/`FailedMount`
6. Run `python3 03-solutions/automated-recovery/recover_pv_detach.py --dry-run`
7. Run `python3 03-solutions/automated-recovery/recover_pv_detach.py`
8. Verify pod transitions to `Running`
9. Run `./04-testing/validation.sh`

**Expected**: Pod recovers, volume reattached, data intact.

---

## Test Case 2: Manual Force Detach Script

**Steps**:
1. Set up failure as in Test Case 1
2. Run `./03-solutions/scripts/force_detach_pv.sh data-postgres-0 database --dry-run`
3. Run `./03-solutions/scripts/force_detach_pv.sh data-postgres-0 database`
4. Delete pod manually: `kubectl delete pod postgres-0 -n database`
5. Verify pod recovers

**Expected**: VolumeAttachment deleted, pod reattaches on recreate.

---

## Test Case 3: CSI Driver Restart Recovery

**Setup**: Simulate wedged CSI driver.

**Steps**:
1. Deploy workload
2. Delete CSI node pod: `kubectl delete pod -n local-path-storage -l component=node`
3. Delete CSI controller pod: `kubectl delete pod -n local-path-storage -l component=controller`
4. Wait for CSI pods ready
5. Trigger pod reschedule: `kubectl delete pod postgres-0 -n database`
6. Verify recovery

**Expected**: CSI driver restarts cleanly, volumes reattach.

---

## Test Case 4: VolumeAttachment Monitoring Alert

**Setup**: Prometheus with kube-state-metrics.

**Steps**:
1. Create stuck VolumeAttachment (manually patch `attached: true` without device)
2. Wait for alert: `VolumeAttachmentStuck > 5m`
3. Verify alert fires with correct labels (pv, pvc, node)
4. Resolve and verify alert clears

**Expected**: Alert fires within 5 minutes of stuck state.

---

## Test Case 5: Multi-AZ Topology Scheduling

**Setup**: Cluster with nodes in multiple zones, StorageClass with `allowedTopologies`.

**Steps**:
1. Label nodes with `topology.kubernetes.io/zone`
2. Create StorageClass with `allowedTopologies` for 2 zones
3. Deploy workload with PVC
4. Simulate zone failure (cordon nodes in one zone)
5. Verify pod reschedules to healthy zone with new volume

**Expected**: Workload fails over to healthy zone automatically.

---

## Test Case 6: End-to-End Validation

**Steps**:
1. Run `./01-simulation/setup.sh`
2. Run `./01-simulation/deploy-workload.sh`
3. Run `./01-simulation/reproduce-failure.sh`
4. Run `python3 03-solutions/automated-recovery/recover_pv_detach.py`
5. Run `./04-testing/validation.sh`
6. Run `./01-simulation/teardown.sh`

**Expected**: All steps pass, validation confirms recovery.