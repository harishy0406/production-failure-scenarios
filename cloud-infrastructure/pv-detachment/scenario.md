# Detailed Scenario Narrative: Persistent Volume Detachment

## Context
At 09:15 UTC, the `postgres-primary` StatefulSet pod on node `worker-2` entered `ContainerCreating` and stalled. Events showed:
```text
Warning  FailedAttachVolume  2m  attachdetach-controller  AttachVolume.Attach failed for volume "pvc-data-postgres-0" : rpc error: code = Internal desc = Failed to attach volume
Warning  FailedMount         30s kubelet                  MountVolume.MountDevice failed for volume "pvc-data-postgres-0" : rpc error: code = Internal desc = Device not found
```

The CSI driver (`local-path-provisioner` in this simulation) lost communication with the storage backend after a transient network partition. The `VolumeAttachment` object remained stuck in `attached: true` state even though the device was no longer accessible on the node.

## Why PV Detachment Occurs
Persistent Volume detachment failures typically stem from:

1. **CSI Driver Bugs/Communication Failure**: The CSI driver's `NodePublishVolume` or `NodeStageVolume` gRPC calls fail due to backend API timeouts, auth expiration, or driver bugs.
2. **Node Reboot Without Graceful Detach**: Node restarts (kernel panic, spot instance termination) before kubelet can issue `NodeUnpublishVolume` / `NodeUnstageVolume`.
3. **Storage Backend Outage**: Cloud provider storage API (EBS, PD, Azure Disk) is temporarily unavailable.
4. **VolumeAttachment Stuck State**: The `VolumeAttachment` CRD retains `attached: true` and `attachmentMetadata` even after the device disappears from `/dev/`.
5. **Multipath/Device Mapper Issues**: On Linux, stale multipath mappings prevent clean reattachment.

## Investigation Path
1. Check pod events for attachment/mount failures:
   ```bash
   kubectl describe pod postgres-0 -n database
   ```

2. Inspect PVC and PV status:
   ```bash
   kubectl get pvc data-postgres-0 -n database -o yaml
   kubectl get pv pvc-xxxx -o yaml
   ```

3. Check VolumeAttachment object:
   ```bash
   kubectl get volumeattachment -o yaml
   ```

4. Check CSI driver pod logs:
   ```bash
   kubectl logs -n kube-system -l app=local-path-provisioner
   ```

5. On the node, verify device presence:
   ```bash
   lsblk | grep <volume-id>
   ```

## Resolution
1. **Force detach**: Patch PV to remove `claimRef`, delete `VolumeAttachment`, wait for CSI driver to cleanup.
2. **Force reattach**: Re-add `claimRef` to PV, or delete pod to trigger reattachment via scheduler.
3. **Restart CSI driver**: If driver is wedged, rollout restart CSI controller/node pods.
4. **Node reboot (last resort)**: Cordon, drain, reboot node to clear kernel device state.