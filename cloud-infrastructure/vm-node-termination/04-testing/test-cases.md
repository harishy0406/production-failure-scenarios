# Test Cases: Cloud VM/Node Termination Recovery

## Test Case 1: Spot Instance Termination - Stateless Workload Recovery

**Setup**: Kind cluster with 2 worker nodes (1 spot, 1 on-demand). Web frontend deployment with 3 replicas and PDB minAvailable=2.

**Steps**:
1. Run `./01-simulation/setup.sh`
2. Run `./01-simulation/deploy-workload.sh`
3. Run `./01-simulation/reproduce-failure.sh` (stops spot worker)
4. Run `python3 03-solutions/automated-recovery/recover_node_termination.py --dry-run`
5. Run `python3 03-solutions/automated-recovery/recover_node_termination.py --force`
6. Run `./04-testing/validation.sh`
7. Run `./01-simulation/teardown.sh`

**Expected**: 
- 2 web-frontend pods rescheduled to on-demand worker
- PDB satisfied (2/2 available)
- All pods Running and Ready
- Validation passes

---

## Test Case 2: Spot Instance Termination - Stateful Workload Recovery

**Setup**: Same cluster. PostgreSQL StatefulSet with 1 replica and PVC.

**Steps**:
1. Run setup and deploy as above
2. Terminate spot worker (postgres pod runs on spot worker)
3. Run recovery tool with --force
4. Run validation

**Expected**:
- Stuck VolumeAttachment cleaned up
- Postgres pod force deleted and recreated on healthy node
- PVC reattached successfully
- Database accessible with data intact
- Validation passes

---

## Test Case 3: No Recovery Needed - Healthy Cluster

**Setup**: Cluster with all nodes healthy.

**Steps**:
1. Run setup and deploy
2. Run recovery tool with --dry-run

**Expected**: 
- Tool reports "No unhealthy worker nodes detected"
- Exits with code 0

---

## Test Case 4: PodDisruptionBudget Enforcement

**Setup**: Deployment with PDB minAvailable=2, 3 replicas. Terminate node with 2 pods.

**Steps**:
1. Deploy workload with PDB
2. Terminate node
3. Verify PDB prevents eviction of last pod if it would violate minAvailable
4. Run recovery

**Expected**:
- PDB respected during eviction
- At least 2 pods always available
- Recovery completes successfully

---

## Test Case 5: Graceful Shutdown Handling (PreStop Hook)

**Setup**: Web frontend with preStop hook (sleep 10). Terminate node.

**Steps**:
1. Deploy with preStop hook
2. Terminate node
3. Observe graceful termination (pod gets SIGTERM, waits 10s, then exits)
4. Verify no connection errors during draining

**Expected**:
- Pods terminate gracefully
- No 5xx errors during transition
- New pods ready before old pods fully terminate

---

## Test Case 6: Multi-AZ Spot Fleet Simulation

**Setup**: Simulated by labeling nodes with topology.kubernetes.io/zone.

**Steps**:
1. Label workers with different zones
2. Deploy with topologySpreadConstraints
3. Terminate one zone's spot worker
4. Verify pods reschedule to other zone

**Expected**:
- Pods spread across zones
- Failure in one zone doesn't take down all replicas
- Recovery maintains zone diversity