# Manual Recovery Runbook: Cloud VM/Node Termination

## Prerequisites
- kubectl configured with cluster access
- AWS CLI configured (for cloud provider actions)
- Access to cloud provider console (EC2, Auto Scaling Groups)

---

## Scenario A: Kubernetes-Native Recovery (Stateless Workloads)

### Steps

1. **Confirm node is permanently lost**:
   ```bash
   kubectl get nodes
   # Node shows NotReady/Unknown for > 5 minutes
   ```

2. **Cordon and drain the node** (if still accessible):
   ```bash
   kubectl cordon <node-name>
   kubectl drain <node-name> --ignore-daemonsets --delete-emptydir-data --force
   ```

3. **Force delete stuck pods** (if drain stuck):
   ```bash
   kubectl get pods --all-namespaces --field-selector spec.nodeName=<node-name>
   kubectl delete pod <pod-name> -n <namespace> --grace-period=0 --force
   ```

4. **Verify pod rescheduling**:
   ```bash
   kubectl get pods -n production -o wide
   # All pods should be Running on healthy nodes
   ```

5. **Delete the Node object** (cleanup):
   ```bash
   kubectl delete node <node-name>
   ```

---

## Scenario B: Stateful Workload Recovery (PVC/PV Issues)

### Steps

1. **Identify stuck StatefulSet pods**:
   ```bash
   kubectl get pods -n production -l app=postgres -o wide
   # Pod stuck in Terminating with FailedAttachVolume/FailedMount events
   ```

2. **Check VolumeAttachment objects**:
   ```bash
   kubectl get volumeattachment
   # Find attachment for the stuck PVC on the terminated node
   ```

3. **Force delete VolumeAttachment**:
   ```bash
   kubectl delete volumeattachment <attachment-name> --grace-period=0 --force
   ```

3. **Force delete the stuck pod**:
   ```bash
   kubectl delete pod postgres-0 -n production --grace-period=0 --force
   ```

4. **Verify StatefulSet recreates pod on healthy node**:
   ```bash
   kubectl get pods -n production -l app=postgres -w
   # Should show new pod Starting -> Running on worker2
   ```

5. **Verify data integrity**:
   ```bash
   kubectl exec -n production postgres-0 -- psql -U postgres -d testdb -c "SELECT COUNT(*) FROM test_table;"
   ```

---

## Scenario C: Cloud Provider Recovery (Replace Node)

### Steps

1. **Identify terminated instance** (AWS):
   ```bash
   aws ec2 describe-instances --filters "Name=instance-state-name,Values=terminated" --query 'Reservations[*].Instances[*].[InstanceId,State.Name,Tags]' --output table
   ```

2. **Check Auto Scaling Group** (if using ASG):
   ```bash
   aws autoscaling describe-auto-scaling-groups --auto-scaling-group-names <asg-name>
   # Verify DesiredCapacity > CurrentCapacity - ASG should launch replacement
   ```

3. **Manually launch replacement** (if no ASG):
   ```bash
   # Get original instance details
   aws ec2 describe-instances --instance-ids <original-instance-id>
   # Launch new instance with same AMI, type, subnet, security groups, IAM role
   aws ec2 run-instances --image-id <ami> --instance-type <type> --subnet-id <subnet> --security-group-ids <sg> --iam-instance-profile Name=<profile> --user-data file://bootstrap.sh
   ```

4. **Bootstrap new node to join cluster**:
   ```bash
   # On new instance, run join command from control plane
   # Or use managed node group (EKS) / node pool (GKE)
   ```

5. **Verify node joins cluster**:
   ```bash
   kubectl get nodes -w
   # New node should appear Ready
   ```

---

## Scenario D: Spot Fleet Diversification Recovery

### Steps

1. **Check Spot Fleet / ASG capacity**:
   ```bash
   aws ec2 describe-spot-fleet-requests --spot-fleet-request-ids <sfr-id>
   # Check fulfilled capacity vs target
   ```

2. **Modify Spot Fleet to add instance types**:
   ```bash
   aws ec2 modify-spot-fleet-request --spot-fleet-request-id <sfr-id> --target-capacity <new-target> --launch-template-configs file://diversified-config.json
   ```

3. **Verify new instances launching**:
   ```bash
   watch -n 10 'aws ec2 describe-spot-fleet-instances --spot-fleet-request-id <sfr-id>'
   ```

---

## Post-Recovery Actions (All Scenarios)

1. **Verify all workloads healthy**:
   ```bash
   kubectl get pods -n production
   kubectl get deployment,statefulset -n production
   ```

2. **Check PodDisruptionBudgets satisfied**:
   ```bash
   kubectl get pdb -n production
   ```

3. **Validate application functionality**:
   ```bash
   # Test web frontend
   kubectl port-forward -n production svc/web-frontend 8080:80 &
   curl http://localhost:8080
   
   # Test database
   kubectl exec -n production postgres-0 -- psql -U postgres -d testdb -c "SELECT 1;"
   ```

4. **Document incident and update runbooks**.