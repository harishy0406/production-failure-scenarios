# Root Cause Analysis: Persistent Volume Detachment

## Incident Timeline

| Time (UTC) | Event |
|---|---|
| 09:10 | Transient network partition between worker-2 and storage backend (simulated by blocking CSI socket). |
| 09:11 | CSI driver `NodePublishVolume` call times out; kubelet marks volume as failed to mount. |
| 09:12 | Pod `postgres-0` enters `ContainerCreating` with `FailedAttachVolume` / `FailedMount` events. |
| 09:13 | `VolumeAttachment` object `csi-xxxx` shows `attached: true` but device missing on node. |
| 09:15 | On-call alerted: `PostgresPrimaryPodPending`. |
| 09:17 | Engineer checks `kubectl describe pod`, sees CSI RPC error. |
| 09:19 | Engineer checks `VolumeAttachment` - stuck in attached state. |
| 09:21 | Engineer deletes `VolumeAttachment` object to force CSI cleanup. |
| 09:22 | CSI driver reconciles, detaches volume, reattaches on pod reschedule. |
| 09:24 | Pod `postgres-0` transitions to `Running`. |

## Root Cause

**Primary Cause**: CSI driver lost connectivity to storage backend during `NodePublishVolume`, leaving `VolumeAttachment` in a stale `attached: true` state without a corresponding block device on the node.

**Contributing Factors**:
1. **No VolumeAttachment health monitoring** - Stuck attachments not detected automatically.
2. **CSI driver lacked retry/timeout handling** for backend communication.
3. **No topology-aware scheduling** - Pod scheduled to node with unhealthy storage path.
4. **Missing `fsGroup` in SecurityContext** - Permission issues on remount (secondary).

## Evidence

### Pod Events
```text
Events:
  Type     Reason              Age    From               Message
  ----     ------              ----   ----               -------
  Warning  FailedAttachVolume  4m     attachdetach       AttachVolume.Attach failed for volume "pvc-data-postgres-0" : rpc error: code = Internal desc = context deadline exceeded
  Warning  FailedMount         2m     kubelet            MountVolume.MountDevice failed for volume "pvc-data-postgres-0" : rpc error: code = Internal desc = device /dev/mapper/local-path-pvc-xxx not found
  Normal   Scheduled           5m     default-scheduler  Successfully assigned database/postgres-0 to worker-2
```

### VolumeAttachment (Stuck State)
```yaml
apiVersion: storage.k8s.io/v1
kind: VolumeAttachment
metadata:
  name: csi-abc123
spec:
  attacher: local-path-provisioner
  nodeName: worker-2
  source:
    persistentVolumeName: pvc-data-postgres-0
  volumeHandle: pvc-data-postgres-0
status:
  attached: true
  attachmentMetadata:
    devicePath: /dev/mapper/local-path-pvc-xxx
  attachError: null
```
Note: `devicePath` in metadata but `lsblk` on worker-2 shows no such device.

### CSI Driver Logs
```text
E0912 09:11:45.123 controller.go:234] NodePublishVolume failed: rpc error: code = DeadlineExceeded desc = context deadline exceeded
E0912 09:11:45.123 node.go:156] Failed to publish volume: connection refused to storage backend
```

### PV/PVC Status
```yaml
# PVC
status:
  phase: Bound
  accessModes:
  - ReadWriteOnce
  capacity:
    storage: 10Gi

# PV
spec:
  claimRef:
    name: data-postgres-0
    namespace: database
  csi:
    driver: local-path-provisioner
    volumeHandle: pvc-data-postgres-0
status:
  phase: Bound
```

## Corrective Actions Taken

1. **Immediate**: Deleted stuck `VolumeAttachment` object to trigger CSI driver cleanup and reattachment.
2. **Short-term**: Restarted CSI driver pods to clear any internal state.
3. **Long-term**: 
   - Added Prometheus alerting on `VolumeAttachment` stuck > 5min.
   - Configured CSI driver `NodePublishVolume` timeout and retry settings.
   - Enabled `VolumeHealthMonitor` alpha feature (if available).
   - Added topology labels to StorageClass for multi-AZ scheduling.