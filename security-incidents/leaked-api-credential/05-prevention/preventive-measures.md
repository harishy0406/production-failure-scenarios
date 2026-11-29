# Preventive Measures: Credential Leaks

## 1. Local Pre-Commit Secret Scanning
Install pre-commit hooks on all development machines to reject commits that contain high-entropy keys or token patterns before they leave local workstations:
- Tools: Gitleaks, detect-secrets, TruffleHog.
- Store a `.gitleaks.toml` or `.pre-commit-config.yaml` in repository roots.

## 2. Automated Repository Push Protection
Enable Secret Scanning and Push Protection in GitHub / GitLab organization settings. Any push containing recognized cloud tokens (AWS, GCP, GitHub, Slack, Stripe) is blocked at the remote before the commit is accepted.

## 3. Dynamic and Short-Lived Credentials
- Replace long-lived static bearer tokens with temporary IAM roles (AWS STS, GCP Workload Identity Federation).
- Use secrets managers (HashiCorp Vault, AWS Secrets Manager) to automatically rotate credentials on a 30-day schedule.
- Separate environments strictly: staging tokens must never grant access to production API scopes.
