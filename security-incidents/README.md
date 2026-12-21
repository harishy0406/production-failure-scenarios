# Security and Configuration Incidents

Case studies focused on incident containment, credential revocation, audit forensics, and remediation of security misconfigurations.

## Focus Areas
- Exposed API tokens, private keys, and credential leakage
- Over-permissive IAM roles and service account privileges
- Unauthorized privilege escalation and lateral movement containment
- Configuration drift and unapproved security policy overrides
- Emergency credential rotation and session revocation

## Scenario Index
| Scenario | Focus Tech | Severity | Status | Path |
|---|---|---|---|---|
| Leaked Production API Credential | Docker, Python, Bash, Git | P1 | Draft | [leaked-api-credential](./leaked-api-credential/) |
| Over-Permissive Service Account | IAM, RBAC | P1 | Draft | [over-permissive-sa](./over-permissive-sa/) |
| Infrastructure Configuration Drift | Terraform, Ansible | P2 | Planned | `config-drift` |
