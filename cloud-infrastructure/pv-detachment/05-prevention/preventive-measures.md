# Preventive Measures: PV Detachment (CSI Failure)

## 1. CSI Driver Health Monitoring

### Liveness/Readiness Probes
Ensure CSI driver pods have proper probes:
```yaml
# CSI Controller Pod
livenessProbe:
  httpGet:
    path: /healthz
    port: 9808
  initialDelaySeconds: 10
  periodSeconds: 30
readinessProbe:
  httpGet:
    path: /healthz
    port: 9808
  initialDelaySeconds: 5
  periodSeconds: 10

# CSI Node Pod (DaemonSet)
livenessProbe:
  exec:
    command: ["/bin/sh", "-c", "csi-node-health-check"]
  initialDelaySeconds: 10
  periodSeconds: 30
```

### VolumeAttachment Monitoring (Prometheus Alerts)
```yaml
# Alert: VolumeAttachment stuck in attached state > 5 minutes
- alert: VolumeAttachmentStuck
  expr: |
    kube_volumeattachment_status_attached{attached="true"}
    and
    (
      time() - kube_volumeattachment_metadata_creation_timestamp_seconds > 300
    )
    and
    on(persistentvolume) kube_persistentvolume_info{pv_type="csi"}
  for: 5m
  labels:
    severity: critical
  annotations:
    summary: "VolumeAttachment {{ $labels.name }} stuck attached for > 5m"
    description: "PV {{ $labels.persistentvolume }} on node {{ $labels.nodename }} may have lost device."

# Alert: CSI driver pod restarts
- alert: CSIDriverRestarting
  expr: |
    increase(kube_pod_container_status_restarts_total{namespace="kube-system", pod=~"csi-.*"}[15m]) > 2
  for: 2m
  labels:
    severity: warning
  annotations:
    summary: "CSI driver pod {{ $labels.pod }} restarting frequently"

# Alert: Attach/Detach operation failures
- alert: CSIAttachDetachFailures
  expr: |
    rate(csi_attacher_operations_total{operation=~"attach|detach",result="error"}[5m]) > 0.1
  for: 3m
  labels:
    severity: critical
  annotations:
    summary: "CSI attach/detach failures detected"
```

---

## 2. Storage Topology (Multi-AZ)

### StorageClass with Allowed Topologies
```yaml
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: fast-ssd-multi-az
provisioner: ebs.csi.aws.com
volumeBindingMode: WaitForFirstConsumer
allowedTopologies:
- matchLabelExpressions:
  - key: topology.kubernetes.io/zone
    values:
    - us-east-1a
    - us-east-1b
    - us-east-1c
parameters:
  type: gp3
  fsType: ext4
```

### Node Labels for Topology
```bash
# Label nodes with zone/region
kubectl label node worker-1 topology.kubernetes.io/zone=us-east-1a
kubectl label node worker-2 topology.kubernetes.io/zone=us-east-1b
kubectl label node worker-3 topology.kubernetes.io/zone=us-east-1c
```

---

## 3. Volume Health Monitoring (Alpha/Beta)

### Enable CSI Volume Health (Kubernetes 1.21+)
```yaml
# CSI Driver deployment - enable health monitoring
args:
- "--enable-volume-health-monitor=true"
- "--volume-health-monitor-interval=30s"
```

### Pod-Level Health Checks
```yaml
# In workload spec
livenessProbe:
  exec:
    command: ["/bin/sh", "-c", "pg_isready -U postgres"]
  initialDelaySeconds: 30
  periodSeconds: 10
  failureThreshold: 3
readinessProbe:
  exec:
    command: ["/bin/sh", "-c", "pg_isready -U postgres"]
  initialDelaySeconds: 5
  periodSeconds: 5
```

---

## 4. CSI Driver Configuration

### Timeout and Retry Settings
```yaml
# CSI Controller args
args:
- "--timeout=60s"
- "--retry-interval=5s"
- "--max-retries=5"

# CSI Node args
args:
- "--node-publish-timeout=30s"
- "--node-unpublish-timeout=30s"
```

### Graceful Node Shutdown
```yaml
# Kubelet config for graceful shutdown
shutdownGracePeriod: 30s
shutdownGracePeriodCriticalPods: 10s
```
This ensures kubelet has time to issue `NodeUnpublishVolume` before node termination.

---

## 5. PVC/PV Protection

### Retain Reclaim Policy (Prevent Accidental Deletion)
```yaml
apiVersion: v1
kind: PersistentVolume
metadata:
  name: postgres-data
spec:
  persistentVolumeReclaimPolicy: Retain
  # ... rest of spec
```

### PVC Finalizers (Default in K8s 1.22+)
PVCs have `kubernetes.io/pvc-protection` finalizer by default.

---

## 6. Node-Level Preventive Measures

### Device Mapper / Multipath Cleanup
```bash
# Add to node startup script or systemd service
#!/bin/bash
# Clean stale multipath mappings on boot
multipath -F
dmsetup remove_all --force 2>/dev/null || true
```

### Kernel Parameters for Storage
```yaml
# /etc/sysctl.d/99-storage.conf
vm.dirty_ratio = 10
vm.dirty_background_ratio = 5
vm.dirty_expire_centisecs = 3000
```

---

## 7. Backup and Disaster Recovery

### Volume Snapshots (CSI Snapshotter)
```yaml
apiVersion: snapshot.storage.k8s.io/v1
kind: VolumeSnapshotClass
metadata:
  name: csi-snapshot-class
driver: ebs.csi.aws.com
deletionPolicy: Delete
---
apiVersion: snapshot.storage.k8s.io/v1
kind: VolumeSnapshot
metadata:
  name: postgres-snapshot-20240115
spec:
  volumeSnapshotClassName: csi-snapshot-class
  source:
    persistentVolumeClaimName: data-postgres-0
```

### Velero for Full Cluster Backup
```bash
velero backup create pv-backup-$(date +%Y%m%d) \
    --include-namespaces database \
    --snapshot-volumes=true
```

---

## 8. Operational Runbooks

### Attach/Detach Failure Runbook
1. Check `VolumeAttachment` status
2. Check CSI driver logs
3. If stuck > 5min: delete `VolumeAttachment`
4. If CSI driver wedged: restart CSI pods
5. If node issue: cordon/drain/reboot node

### Monthly CSI Health Check
- [ ] Review CSI driver version, upgrade if needed
- [ ] Check `VolumeAttachment` count vs PVC count
- [ ] Verify no stale `VolumeAttachment` objects
- [ ] Test snapshot/restore in staging
- [ ] Review Prometheus alerts for CSI metrics
- [ ] Verify multi-AZ topology labels on nodes

---

## Summary Checklist

| Measure | Priority | Effort | Implemented |
|---|---|---|---|
| CSI Driver Probes | P0 | Low | ☐ |
| VolumeAttachment Alerting | P0 | Low | ☐ |
| Multi-AZ Topology | P1 | Medium | ☐ |
| CSI Timeout/Retry Config | P1 | Low | ☐ |
| Graceful Node Shutdown | P1 | Low | ☐ |
| Volume Health Monitoring | P1 | Medium | ☐ |
| Retain Reclaim Policy | P0 | Low | ☐ |
| Snapshot/Backup Strategy | P0 | Medium | ☐ |
| Device Mapper Cleanup | P2 | Low | ☐ |
| Monthly Health Check | P2 | Low | ☐ |