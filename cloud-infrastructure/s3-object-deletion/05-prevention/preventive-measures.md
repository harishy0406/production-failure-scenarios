# Preventive Measures: S3 Object Deletion

## 1. Enable S3 Versioning (Critical)

**Why**: Versioning creates delete markers instead of permanent deletion. Previous versions remain recoverable.

**Implementation**:
```bash
aws s3api put-bucket-versioning \
    --bucket ml-artifacts-prod \
    --versioning-configuration Status=Enabled
```

**Verification**:
```bash
aws s3api get-bucket-versioning --bucket ml-artifacts-prod
# Should return: {"Status": "Enabled"}
```

---

## 2. Enable MFA Delete (High-Security Buckets)

**Why**: Requires MFA authentication for `DeleteObjectVersion` and `PutBucketVersioning`, preventing accidental or malicious deletion even with valid credentials.

**Implementation** (requires root or MFA-authenticated session):
```bash
aws s3api put-bucket-versioning \
    --bucket ml-artifacts-prod \
    --versioning-configuration Status=Enabled,MFADelete=Enabled \
    --mfa "arn:aws:iam::123456789012:mfa/root 123456"
```

---

## 3. Bucket Policy: Deny Destructive Actions for Non-Admins

**Why**: Prevents non-admin principals from deleting objects, deleting versions, or modifying lifecycle policies.

**Policy Example**:
```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "DenyDestructiveActionsForNonAdmins",
      "Effect": "Deny",
      "Principal": "*",
      "Action": [
        "s3:DeleteObject",
        "s3:DeleteObjectVersion",
        "s3:PutLifecycleConfiguration",
        "s3:PutBucketVersioning",
        "s3:PutReplicationConfiguration"
      ],
      "Resource": [
        "arn:aws:s3:::ml-artifacts-prod",
        "arn:aws:s3:::ml-artifacts-prod/*"
      ],
      "Condition": {
        "StringNotEquals": {
          "aws:PrincipalArn": [
            "arn:aws:iam::123456789012:role/AdminRole",
            "arn:aws:iam::123456789012:user/s3-admin"
          ]
        }
      }
    }
  ]
}
```

**Apply**:
```bash
aws s3api put-bucket-policy --bucket ml-artifacts-prod --policy file://bucket-policy.json
```

---

## 4. Cross-Region Replication (CRR)

**Why**: Provides a live replica in another region for disaster recovery when versioning alone isn't sufficient (e.g., bucket-level disaster).

**Implementation**:
1. Create replica bucket in another region (e.g., `us-west-2`).
2. Enable versioning on both buckets.
3. Create IAM role for replication.
4. Configure replication rule:
```json
{
  "Role": "arn:aws:iam::123456789012:role/s3-replication-role",
  "Rules": [
    {
      "ID": "ReplicateAll",
      "Status": "Enabled",
      "Priority": 1,
      "Filter": { "Prefix": "" },
      "Destination": {
        "Bucket": "arn:aws:s3:::ml-artifacts-prod-replica",
        "StorageClass": "STANDARD"
      }
    }
  ]
}
```

---

## 5. Lifecycle Policy Validation in CI/CD

**Why**: Catches misconfigured expiration days before they reach production.

**Validation Script** (`validate_lifecycle.py`):
```python
#!/usr/bin/env python3
import json
import sys

MAX_EXPIRATION_DAYS = 30  # Minimum allowed
MIN_EXPIRATION_DAYS = 7   # Maximum allowed for critical prefixes

def validate(policy_file):
    with open(policy_file) as f:
        config = json.load(f)

    for rule in config.get("Rules", []):
        expiration = rule.get("Expiration", {})
        days = expiration.get("Days")
        if days is not None:
            if days < MIN_EXPIRATION_DAYS:
                print(f"ERROR: Rule '{rule.get('ID')}' has Expiration.Days={days} (minimum {MIN_EXPIRATION_DAYS})")
                return False
            if days > MAX_EXPIRATION_DAYS and "models/" in rule.get("Filter", {}).get("Prefix", ""):
                print(f"WARNING: Rule '{rule.get('ID')}' has long expiration ({days} days) for models prefix")
    return True

if __name__ == "__main__":
    if len(sys.argv) != 2:
        print("Usage: validate_lifecycle.py <policy.json>")
        sys.exit(1)
    sys.exit(0 if validate(sys.argv[1]) else 1)
```

**CI Integration** (GitHub Actions):
```yaml
- name: Validate S3 Lifecycle Policy
  run: python validate_lifecycle.py lifecycle-policy.json
```

---

## 6. S3 Access Logging & CloudTrail Data Events

**Why**: Provides audit trail for all object-level operations including deletions.

**Enable Access Logs**:
```bash
aws s3api put-bucket-logging \
    --bucket ml-artifacts-prod \
    --bucket-logging-status '{
        "LoggingEnabled": {
            "TargetBucket": "ml-artifacts-access-logs",
            "TargetPrefix": "ml-artifacts-prod/"
        }
    }'
```

**Enable CloudTrail Data Events**:
```bash
aws cloudtrail put-event-selectors \
    --trail-name s3-audit-trail \
    --event-selectors '[{
        "ReadWriteType": "WriteOnly",
        "IncludeManagementEvents": false,
        "DataResources": [{
            "Type": "AWS::S3::Object",
            "Values": ["arn:aws:s3:::ml-artifacts-prod/"]
        }]
    }]'
```

---

## 7. S3 Event Notifications for Deletion Alerts

**Why**: Real-time alerting when objects are deleted.

**Configuration** (via EventBridge or SNS):
```bash
aws s3api put-bucket-notification-configuration \
    --bucket ml-artifacts-prod \
    --notification-configuration '{
        "EventBridgeConfiguration": {}
    }'
```

Then create EventBridge rule:
```json
{
  "Source": ["aws.s3"],
  "DetailType": ["Object Deleted"],
  "Detail": {
    "bucket": { "name": ["ml-artifacts-prod"] }
  }
}
```

Target: SNS topic → PagerDuty / Slack / Email.

---

## 8. S3 Object Lock (Compliance Mode)

**Why**: WORM (Write Once Read Many) protection for regulatory compliance. Prevents deletion for retention period.

**Implementation**:
```bash
# Enable Object Lock on new bucket only (cannot enable on existing)
aws s3api create-bucket \
    --bucket ml-artifacts-prod-locked \
    --object-lock-enabled-for-bucket

# Set default retention
aws s3api put-object-lock-configuration \
    --bucket ml-artifacts-prod-locked \
    --object-lock-configuration '{
        "ObjectLockEnabled": "Enabled",
        "Rule": {
            "DefaultRetention": {
                "Mode": "COMPLIANCE",
                "Days": 365
            }
        }
    }'
```

---

## Summary Checklist

| Measure | Priority | Effort | Implemented |
|---|---|---|---|
| Versioning Enabled | P0 | Low | ☐ |
| MFA Delete | P1 | Medium | ☐ |
| Bucket Policy (Deny Delete) | P0 | Low | ☐ |
| Cross-Region Replication | P1 | High | ☐ |
| Lifecycle CI Validation | P0 | Low | ☐ |
| Access Logs + CloudTrail | P0 | Low | ☐ |
| Event Notifications | P1 | Low | ☐ |
| Object Lock (if applicable) | P2 | Medium | ☐ |