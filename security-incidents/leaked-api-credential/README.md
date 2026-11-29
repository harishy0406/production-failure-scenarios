---
title: "Leaked Production API Credential"
category: "security-incidents"
severity: "P1"
technologies: ["Docker", "Python", "Bash", "Git"]
difficulty: "Beginner"
estimated_time: "15m"
status: "Draft"
---

# Scenario: Leaked Production API Credential

## 1. Summary
A high-privilege production API token is accidentally committed to a public Git repository or exposed in an unauthenticated application log. Automated secret scanning detects the exposure, triggering an emergency security incident. 

Engineers must execute containment within minutes: revoking the compromised credential, provisioning a cryptographically secure replacement without downtime, reloading the API gateway authentication cache, and analyzing access logs to determine if malicious actors exploited the token during the exposure window.

## 2. Metadata
- **Category:** Security & Configuration Incidents
- **Severity:** P1 (High security compromise risk)
- **Primary Tech:** Docker, Python, Bash, Git
- **Estimated Time:** 15 minutes
- **Status:** Draft

## 3. Quick Start
Execute the following commands from this scenario directory:

1. **Start the sandbox gateway:**
   ```bash
   ./01-simulation/setup.sh
   ```
2. **Simulate the credential exposure:**
   ```bash
   ./01-simulation/reproduce-failure.sh
   ```
3. **Investigate the exposure window:**
   Follow audit steps in `02-root-cause-analysis/analysis.md` using `curl` and gateway access logs.
4. **Execute emergency revocation and rotation:**
   Follow manual steps in `03-solutions/manual-recovery/runbook.md` or execute the automated rotation script:
   ```bash
   python3 03-solutions/automated-recovery/rotate_token.py
   ```
5. **Validate containment:**
   ```bash
   ./04-testing/validation.sh
   ```
6. **Teardown the sandbox:**
   ```bash
   ./01-simulation/teardown.sh
   ```

## 4. Incident Impact
- **Blast Radius:** All backend resources accessible by the leaked API token scope.
- **RTO:** Under 5 minutes for revocation and token rotation.
- **RPO:** Zero (security incident, not a data corruption event).

## 5. Recovery Approaches
- **Approach 1 (Manual):** Revoke the compromised token in the token store, hot-reload the gateway, generate a fresh secret, and verify the leaked token receives HTTP 401.
- **Approach 2 (Automated):** Run `rotate_token.py` to atomically invalidate the exposed token, issue a secure replacement, and reload the gateway.

## 6. Prevention
- Configure pre-commit secret scanners (e.g. Gitleaks, detect-secrets, TruffleHog) on developer workstations.
- Enable automated push protection and secret scanning in GitHub / GitLab repositories.
- Use short-lived, rotatable OAuth/IAM tokens instead of long-lived static bearer keys.
