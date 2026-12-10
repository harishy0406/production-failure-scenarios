# Manual Recovery Runbook: Persistent Volume Detachment

## Prerequisites
- `kubectl` access to cluster
- Node SSH access (for device verification)
- CSI driver knowledge (local-path, aws-ebs, gcp-pd, azure-disk)

---

## Scenario: Stuck VolumeAttachment (Device Missing on Node)

### Symptoms
- Pod in `ContainerCreating` or `CrashLoopBackOff`
- Events: `FailedAttachVolume`, `FailedMount`
- `VolumeAttachment` shows `attached: true` but `lsblk` on node shows no device

### Steps

1. **Identify affected resources**:
   ```bash
   # Get pod details
   kubectl describe pod <pod-name> -n <namespace>
   
   # Get PVC and PV
   kubectl get pvc <pvc-name> -n <namespace> -o yaml
   PV=$(kubectl get pvc <pvc-name> -n <namespace> -o jsonpath='{.spec.volumeName}')
   
   # Get VolumeAttachment
   kubectl get volumeattachment -o yaml
   VA=$(kubectl get volumeattachment -o jsonpath="{.items[?(@.spec.source.persistentVolumeName=='$PV')].metadata.name}")
   ```

2. **Verify device missing on node**:
   ```bash
   NODE=$(kubectl get volumeattachment "$VA" -o jsonpath='{.spec.nodeName}')
   # SSH to node and check
   ssh "$NODE" "lsblk | grep <volume-handle>"
   # Or check /dev/disk/by-id/
   ```

3. **Force detach: Delete VolumeAttachment**:
   ```bash
   kubectl delete volumeattachment "$VA" --wait=false
   ```
   This triggers CSI driver `NodeUnpublishVolume` / `NodeUnstageVolume` cleanup.

4. **Wait for CSI driver to reconcile** (10-30 seconds):
   ```bash
   kubectl get volumeattachment "$VA" 2>&1 | grep -q "NotFound" && echo "Deleted"
   ```

5. **Force reattach: Delete pod to trigger reschedule**:
   ```bash
   kubectl delete pod <pod-name> -n <namespace> --wait=false
   ```
   The StatefulSet controller will recreate the pod, triggering new attachment.

6. **Verify recovery**:
   ```bash
   kubectl wait --for=condition=ready pod/<pod-name> -n <namespace> --timeout=120s
   kubectl get volumeattachment -o yaml
   ```

---

## Scenario: CSI Driver Wedged (Requires Driver Restart)

### Symptoms
- Multiple pods stuck attaching volumes
- CSI driver pods show errors in logs
- `VolumeAttachment` objects not reconciling

### Steps

1. **Restart CSI node pods** (on affected nodes):
   ```bash
   kubectl delete pod -n kube-system -l app=local-path-provisioner,component=node
   ```

2. **Restart CSI controller pod**:
   ```bash
   kubectl delete pod -n kube-system -l app=local-path-provisioner,component=controller
   ```

3. **Wait for CSI pods ready**:
   ```bash
   kubectl wait --for=condition=ready pod -l app=local-path-provisioner -n kube-system --timeout=120s
   ```

4. **Force reattachment** (repeat steps 3-5 from previous scenario).

---

## Scenario: Node-Level Issue (Requires Node Reboot)

### Symptoms
- All volumes on node stuck
- Device mapper/multipath stale entries
- Kernel logs show I/O errors

### Steps

1. **Cordon and drain node**:
   ```bash
   kubectl cordon <node-name>
   kubectl drain <node-name> --ignore-daemonsets --delete-emptydir-data --force
   ```

2. **Reboot node** (via cloud console or SSH):
   ```bash
   ssh <node-name> "sudo reboot"
   ```

3. **Uncordon node**:
   ```bash
   kubectl uncordon <node-name>
   ```

4. **Verify pods rescheduled and volumes attached**:
   ```bash
   kubectl get pods -A -o wide | grep <node-name>
   ```

---

## Post-Recovery Verification

1. **Application health**: Check pod logs, application endpoints.
2. **Data integrity**: Verify database consistency, file checksums.
3. **VolumeAttachment clean**: No stale objects.
4. **CSI driver healthy**: All pods `Running`, no error logs.