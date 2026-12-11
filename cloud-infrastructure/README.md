# Cloud and Infrastructure Failure Scenarios

Handling containerization breakdowns, container orchestrator state failures, infrastructure provisioning bugs, and cloud resource degradations.

## Focus Areas
- Docker container startup crashes and zombie processes
- Kubernetes Pod CrashLoopBackOff and OOMKilled events
- Cloud virtual machine or node host terminations
- Cloud storage (S3/blob) accidental deletion and lifecycle policy issues
- Persistent Volume (PV) claim attachments and storage lockouts

## Scenario Index
| Scenario | Focus Tech | Severity | Status | Path |
|---|---|---|---|---|
| Docker Container Crash Loop | Docker, Compose, Linux | P1 | Draft | [docker-container-crash-loop](./docker-container-crash-loop/) |
| Kubernetes Pod CrashLoopBackOff | Kubernetes, kind/minikube | P1 | Draft | [k8s-pod-crash-loop](./k8s-pod-crash-loop/) |
| S3 Bucket Object Deletion | LocalStack / AWS | P2 | Draft | [s3-object-deletion](./s3-object-deletion/) |
| Persistent Volume Storage Detachment | Kubernetes | P2 | Draft | [pv-detachment](./pv-detachment/) |
| Cloud VM/Node Termination | AWS EC2, Kubernetes, LocalStack | P1 | Draft | [vm-node-termination](./vm-node-termination/) |
