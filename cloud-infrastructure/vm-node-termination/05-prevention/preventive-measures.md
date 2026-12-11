# Preventive Measures: Cloud VM/Node Termination

## 1. Spot Instance Interruption Handler (Critical)

**Why**: AWS provides a 2-minute warning before spot instance termination via the instance metadata service. A handler can gracefully cordon and drain the node before termination.

**Implementation** (Deploy as DaemonSet):
```yaml
# aws-node-termination-handler DaemonSet
apiVersion: apps/v1
kind: DaemonSet
metadata:
  name: aws-node-termination-handler
  namespace: kube-system
spec:
  selector:
    matchLabels:
      app: aws-node-termination-handler
  template:
    metadata:
      labels:
        app: aws-node-termination-handler
    spec:
      hostNetwork: true
      containers:
      - name: termination-handler
        image: aws/aws-node-termination-handler:latest
        env:
        - name: NODE_NAME
          valueFrom:
            fieldRef:
              fieldPath: spec.nodeName
        - name: CHECK_SCHEDULED_EVENTS
          value: "true"
        - name: CHECK_METADATA
          value: "true"
        - name: POD_DRAIN_TIMEOUT
          value: "90"
        securityContext:
          privileged: true
        volumeMounts:
        - name: docker-sock
          mountPath: /var/run/docker.sock
      volumes:
      - name: docker-sock
        hostPath:
          path: /var/run/docker.sock
      tolerations:
      - operator: Exists
```

**Alternative**: Use `kubectl drain` via EC2 User Data or SSM Run Command on interruption notice.

---

## 2. Pod Disruption Budgets (PDBs) for Critical Workloads

**Why**: PDBs ensure minimum availability during voluntary disruptions (including node drain).

**Implementation**:
```yaml
# For Deployments (stateless)
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: critical-app-pdb
spec:
  minAvailable: 2  # or percentage: "50%"
  selector:
    matchLabels:
      app: critical-app

---
# For StatefulSets (stateful)
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: postgres-pdb
spec:
  minAvailable: 1
  selector:
    matchLabels:
      app: postgres
```

**Best Practice**: Set `minAvailable` to N-1 for N replicas, or use percentage for horizontal scaling.

---

## 3. Graceful Application Shutdown (preStop Hooks)

**Why**: Applications need time to finish in-flight requests, close connections, and flush buffers before SIGKILL.

**Implementation** in pod spec:
```yaml
spec:
  containers:
  - name: app
    image: myapp:latest
    lifecycle:
      preStop:
        exec:
          command: ["/bin/sh", "-c", "sleep 15"]  # Wait for endpoint removal
    # Application must handle SIGTERM gracefully:
    # - Stop accepting new requests
    # - Finish processing in-flight requests (max 30s)
    # - Close DB connections, flush caches
    # - Exit(0)
```

**Application Code Pattern** (Go example):
```go
func main() {
    sigs := make(chan os.Signal, 1)
    signal.Notify(sigs, syscall.SIGTERM)
    go func() {
        <-sigs
        log.Println("SIGTERM received, starting graceful shutdown")
        server.SetKeepAlivesEnabled(false)
        ctx, cancel := context.WithTimeout(context.Background(), 30*time.Second)
        defer cancel()
        if err := server.Shutdown(ctx); err != nil {
            log.Fatal(err)
        }
        db.Close()
        cache.Flush()
        os.Exit(0)
    }()
    // ... start server
}
```

---

## 4. Multi-AZ and Instance Type Diversification

**Why**: Spot capacity varies by AZ and instance type. Diversification reduces simultaneous termination risk.

**Implementation** (EC2 Fleet / Spot Fleet):
```json
{
  "LaunchTemplateConfigs": [
    {
      "LaunchTemplateSpecification": { "LaunchTemplateId": "lt-123", "Version": "$Latest" },
      "Overrides": [
        { "InstanceType": "m5.large", "AvailabilityZone": "us-east-1a", "WeightedCapacity": 1 },
        { "InstanceType": "m5.xlarge", "AvailabilityZone": "us-east-1a", "WeightedCapacity": 2 },
        { "InstanceType": "m5.large", "AvailabilityZone": "us-east-1b", "WeightedCapacity": 1 },
        { "InstanceType": "m5.xlarge", "AvailabilityZone": "us-east-1b", "WeightedCapacity": 2 },
        { "InstanceType": "m6i.large", "AvailabilityZone": "us-east-1a", "WeightedCapacity": 1 },
        { "InstanceType": "m6i.large", "AvailabilityZone": "us-east-1b", "WeightedCapacity": 1 },
        { "InstanceType": "r5.large", "AvailabilityZone": "us-east-1a", "WeightedCapacity": 1 }
      ]
    }
  ],
  "TargetCapacity": 10,
  "AllocationStrategy": "capacity-optimized-prioritized",
  "SpotMaintenanceStrategies": {
    "CapacityRebalance": { "ReplacementStrategy": "launch-before-terminate" }
  }
}
```

**Kubernetes Topology Spread**:
```yaml
spec:
  topologySpreadConstraints:
  - maxSkew: 1
    topologyKey: topology.kubernetes.io/zone
    whenUnsatisfiable: ScheduleAnyway
    labelSelector:
      matchLabels:
        app: critical-app
  - maxSkew: 1
    topologyKey: kubernetes.io/hostname
    whenUnsatisfiable: ScheduleAnyway
    labelSelector:
      matchLabels:
        app: critical-app
```

---

## 5. Node Auto-Repair and Auto-Provisioning

**Why**: Automatically replaces unhealthy nodes without manual intervention.

**GKE Node Auto-Repair**:
```bash
gcloud container node-pools update my-pool \
    --cluster=my-cluster \
    --enable-auto-repair
```

**EKS Managed Node Groups**:
```yaml
# Node group config with auto-recovery
apiVersion: eksctl.io/v1alpha5
kind: ClusterConfig
managedNodeGroups:
- name: spot-workers
  instanceType: m5.large
  spot: true
  minSize: 2
  maxSize: 10
  desiredCapacity: 3
  labels:
    node-type: spot
  tags:
    k8s.io/cluster-autoscaler/enabled: "true"
  iam:
    withAddonPolicies:
      autoScaler: true
```

**Cluster Autoscaler** (self-managed):
```yaml
# Deploy cluster-autoscaler with appropriate IAM permissions
# Auto-scales node groups based on pending pods
```

---

## 6. Capacity Reservations and Savings Plans

**Why**: Guarantee baseline On-Demand capacity for critical workloads.

**Implementation**:
```bash
# Create Capacity Reservation for critical baseline
aws ec2 create-capacity-reservation \
    --instance-type m5.large \
    --instance-platform Linux/UNIX \
    --availability-zone us-east-1a \
    --instance-count 3 \
    --end-date-type unlimited

# Purchase Savings Plan for predictable workloads
aws savingsplans create-savings-plan \
    --savings-plan-offering-id <offering-id> \
    --commitment 0.50 \
    --purchase-time $(date -u +%Y-%m-%dT%H:%M:%SZ)
```

---

## 7. Monitoring and Alerting

**Why**: Early detection of node health issues and capacity constraints.

**Prometheus Alerts**:
```yaml
groups:
- name: node-termination
  rules:
  - alert: NodeNotReady
    expr: kube_node_status_condition{condition="Ready",status="true"} == 0
    for: 2m
    labels:
      severity: critical
    annotations:
      summary: "Node {{ $labels.node }} NotReady for 2 minutes"

  - alert: SpotInterruptionNoticeReceived
    expr: increase(aws_spot_interruption_notices_total[5m]) > 0
    labels:
      severity: warning
    annotations:
      summary: "Spot interruption notice received for {{ $labels.instance_id }}"

  - alert: PodDisruptionBudgetViolated
    expr: kube_pod_disruption_budget_status_current_healthy < kube_pod_disruption_budget_status_desired_healthy
    for: 1m
    labels:
      severity: critical
    annotations:
      summary: "PDB {{ $labels.namespace }}/{{ $labels.pdb }} violated"

  - alert: NodeCapacityPressure
    expr: (kube_node_status_allocatable{resource="cpu"} - kube_pod_container_resource_requests{resource="cpu"}) / kube_node_status_allocatable{resource="cpu"} < 0.1
    for: 5m
    labels:
      severity: warning
    annotations:
      summary: "Node {{ $labels.node }} has <10% CPU capacity remaining"
```

---

## 8. Persistent Volume Protection

**Why**: Prevent data loss and attachment conflicts during node termination.

**CSI Driver Configuration**:
```yaml
# Ensure CSI driver supports volume attachment limits and force detach
# AWS EBS CSI Driver:
# --enable-volume-attachment-limit=true
# --enable-force-detach=true
```

**PVC Retention Policy**:
```yaml
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: postgres-data
  annotations:
    pv.kubernetes.io/bind-completed: "yes"
spec:
  # ... spec
---
# For StatefulSets, ensure proper cleanup
spec:
  persistentVolumeClaimRetentionPolicy:
    whenDeleted: Retain
    whenScaled: Retain
```

---

## Summary Checklist

| Measure | Priority | Effort | Implemented |
|---|---|---|---|
| Spot Interruption Handler | P0 | Low | ☐ |
| Pod Disruption Budgets | P0 | Low | ☐ |
| Graceful Shutdown (preStop) | P0 | Medium | ☐ |
| Multi-AZ Diversification | P1 | Medium | ☐ |
| Instance Type Diversification | P1 | Medium | ☐ |
| Node Auto-Repair/Provisioning | P1 | High | ☐ |
| Capacity Reservations | P2 | Medium | ☐ |
| Monitoring/Alerting | P0 | Low | ☐ |
| PV Force Detach Config | P1 | Low | ☐ |
| Regular DR Drills | P2 | Medium | ☐ |