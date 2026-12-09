---
title: "S3 Bucket Object Deletion (Accidental or Lifecycle)"
category: "cloud-infrastructure"
severity: "P2"
technologies: ["AWS S3", "LocalStack", "Python", "Bash", "Docker"]
difficulty: "Intermediate"
estimated_time: "20m"
status: "Draft"
---

# Scenario: S3 Bucket Object Deletion (Accidental or Lifecycle)

## 1. Summary
A critical data object (or entire prefix) is deleted from an S3 bucket, either by an accidental manual `aws s3 rm --recursive`, a misconfigured lifecycle policy with `Expiration` days set too aggressively, or a buggy application script that issues bulk `DeleteObjects` calls. The application reads from this bucket at startup or runtime and fails with `NoSuchKey` or `404 Not Found`.

This scenario covers detecting object loss via application errors and S3 access logs, recovering from versioning-enabled buckets, restoring from cross-region replication (CRR), and implementing preventive guardrails (MFA Delete, bucket policies, lifecycle validation).

## 2. Metadata
- **Category:** Cloud & Infrastructure
- **Severity:** P2 (Data unavailability; recovery possible but time-sensitive)
- **Primary Tech:** AWS S3, LocalStack (local simulation), Python boto3, Bash, Docker
- **Estimated Time:** 20 minutes
- **Status:** Draft

## 3. Quick Start
Run these commands from this scenario directory:

1. **Start the sandbox environment (LocalStack S3):**
   ```bash
   ./01-simulation/setup.sh
   ```

2. **Populate bucket with test objects:**
   ```bash
   ./01-simulation/populate-bucket.sh
   ```

3. **Trigger the object deletion failure:**
   ```bash
   ./01-simulation/reproduce-failure.sh
   ```

4. **Investigate the root cause:**
   Follow diagnostic steps in `02-root-cause-analysis/analysis.md` using AWS CLI and application logs.

5. **Execute recovery:**
   Follow manual steps in `03-solutions/manual-recovery/runbook.md` or execute the automated recovery tool:
   ```bash
   python3 03-solutions/automated-recovery/recover_s3_objects.py
   ```

6. **Validate recovery:**
   ```bash
   ./04-testing/validation.sh
   ```

7. **Teardown the sandbox:**
   ```bash
   ./01-simulation/teardown.sh
   ```

## 4. Incident Impact
- **Blast Radius:** All services reading from the affected bucket prefix (e.g., ML model artifacts, config files, user uploads).
- **RTO:** 5-30 minutes depending on versioning status and replication lag.
- **RPO:** Zero if versioning enabled; otherwise data since last backup.

## 5. Recovery Approaches
- **Approach 1 (Manual - Versioning Enabled):** List object versions, identify delete marker, and restore previous version.
- **Approach 2 (Manual - Cross-Region Replication):** Copy object from replica bucket in another region.
- **Approach 3 (Automated):** Run `recover_s3_objects.py` to detect deletion, find latest version or replica, and restore.

## 6. Prevention
- Enable S3 Versioning on all critical buckets.
- Enable MFA Delete for additional protection against accidental deletion.
- Use bucket policies with explicit `Deny` on `DeleteObject` for non-admin principals.
- Validate lifecycle policies in CI/CD before applying.
- Enable S3 Access Logs and CloudTrail data events for audit trail.