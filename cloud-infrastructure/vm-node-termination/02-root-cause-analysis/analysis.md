# Root Cause Analysis: Cloud VM/Node Termination

## Incident Timeline

| Time (UTC) | Event |
|---|---|
| 10:00 | Spot instance `i-0a1b2c3d4e5f6g7h8` (worker node `vm-termination-kind-worker1`) receives interruption notice via metadata service `http://169.254.169.254/latest/meta-data/spot/termination-time` |
| 10:00:30 | Node termination handler (if configured) should receive SIGTERM, begin graceful pod eviction |
| 10:01:00 | No handler configured; node abruptly stops. Kubelet loses contact with API server |
| 10:01:30 | Kubernetes marks node `NotReady` (controller-manager node-monitor grace period: 40s default) |
| 10:02:00 | Pods on node marked `Terminating`/`Unknown`. PDBs evaluated for eviction eligibility |
| 10:02:30 | `web-frontend` pods (2 of 3) evicted; rescheduled to `vm-termination-kind-worker2` (on-demand) |
| 10:03:00 | `postgres` pod (StatefulSet) stuck in `Terminating` - PV attachment conflict on stopped node |
| 10:05:00 | On-call alerted: `NodeNotReady`, `PodsPending`, `PVCAttachFailed` |

## Root Cause

**Primary Cause**: Spot instance interruption without graceful termination handling.

**Contributing Factors**:
1. **No Spot Interruption Handler**: No daemon (e.g., `aws-node-termination-handler`) running to detect 2-minute warning and cordon/drain node.
2. **Single AZ Deployment**: Both workers in same AZ; no cross-AZ redundancy for spot capacity.
3. **StatefulSet PV Detachment Delay**: `postgres` pod cannot be force-deleted because PV is still attached to terminated node (volume attachment not cleaned up).
4. **Insufficient PDB Configuration**: `postgres` PDB `minAvailable: 1` prevents eviction when only 1 replica exists.
5. **No Node Auto-Provisioning**: Cluster doesn't automatically launch replacement node.

## Evidence

### Kubernetes Node Status
```bash
$ kubectl get nodes -L node-type
NAME                           STATUS     ROLES           AGE   VERSION   NODE-TYPE
vm-termination-kind-control    Ready      control-plane   15m   v1.28.0
vm-termination-kind-worker1    NotReady   <none>          14m   v1.28.0   spot
vm-termination-kind-worker2    Ready      <none>          14m   v1.28.0   on-demand
```

### Pod Status After Termination
```bash
$ kubectl get pods -n production -o wide
NAME                            READY   STATUS        RESTARTS   AGE   NODE
web-frontend-5d7b8c9f9-2xj4k    1/1     Running       0          12m   vm-termination-kind-worker2
web-frontend-5d7b8c9f9-7z9m2    0/1     Terminating   0          12m   vm-termination-kind-worker1
web-frontend-5d7b8c9f9-qr8v4    1/1     Running       0          12m   vm-termination-kind-worker2
postgres-0                      0/1     Terminating   0          12m   vm-termination-kind-worker1
```

### Events Showing Node Loss and PV Conflict
```bash
$ kubectl get events -n production --sort-by=.metadata.creationTimestamp
LAST SEEN   TYPE      REASON              OBJECT                  MESSAGE
5m          Normal    NodeNotReady        node/worker1            Node worker1 status is now: NodeNotReady
4m          Normal    NodeUnreachable     node/worker1            Node worker1 is unreachable
4m          Normal    PodEvicted          pod/web-frontend-...    The node was low on resource: pods
3m          Warning   FailedAttachVolume  pod/postgres-0          Attachment failed: volume "pvc-xyz" is already attached to node "worker1"
3m          Warning   FailedMount         pod/postgres-0          Unable to attach or mount volumes
```

### Cloud Provider Spot Interruption Notice (Simulated)
```json
{
  "action": "terminate",
  "time": "2024-01-15T10:00:00Z",
  "instance-id": "i-0a1b2c3d4e5f6g7h8",
  "instance-type": "m5.large"
}
```

## Corrective Actions Taken

1. **Immediate**: Force delete stuck `postgres` pod to allow rescheduling:
   ```bash
   kubectl delete pod postgres-0 -n production --grace-period=0 --force
   ```

2. **Immediate**: Manually detach stuck PV from terminated node:
   ```bash
   # In AWS: aws ec2 detach-volume --volume-id vol-xyz --instance-id i-xyz --force
   # In kind: Clean up volumeattachment CR
   kubectl delete volumeattachment csi-xyz --grace-period=0 --force
   ```

3. **Short-term**: Deploy `aws-node-termination-handler` DaemonSet to handle spot notices.

4. **Short-term**: Configure Node Auto-Provisioning / Cluster Autoscaler.

5. **Long-term**: Redesign for multi-AZ spot fleet with instance diversification.

6. **Long-term**: Implement graceful shutdown in applications (SIGTERM handling, preStop hooks).