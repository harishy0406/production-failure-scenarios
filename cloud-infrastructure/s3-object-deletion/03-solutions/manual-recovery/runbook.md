# Manual Recovery Runbook: S3 Object Deletion

## Prerequisites
- AWS CLI configured with appropriate permissions
- Access to the affected bucket and (if applicable) replica bucket
- Knowledge of the deleted object key(s)

---

## Scenario A: Versioning Enabled (Delete Marker Present)

### Steps

1. **List object versions** to confirm delete marker exists:
   ```bash
   aws s3api list-object-versions \
       --bucket ml-artifacts-prod \
       --prefix models/v3.2/
   ```
   Look for a `DeleteMarkers` entry with `IsLatest: true` for the deleted key.

2. **Delete the delete marker** to restore the previous version:
   ```bash
   aws s3api delete-object \
       --bucket ml-artifacts-prod \
       --key models/v3.2/model.pkl \
       --version-id <DELETE_MARKER_VERSION_ID>
   ```

3. **Verify restoration**:
   ```bash
   aws s3api head-object --bucket ml-artifacts-prod --key models/v3.2/model.pkl
   aws s3 cp s3://ml-artifacts-prod/models/v3.2/model.pkl /tmp/verify.pkl
   ```

---

## Scenario B: Cross-Region Replication (CRR) Enabled, Versioning Disabled

### Steps

1. **Confirm CRR configuration** and replica bucket name:
   ```bash
   aws s3api get-bucket-replication --bucket ml-artifacts-prod
   ```
   Note the `Destination.Bucket` ARN (e.g., `arn:aws:s3:::ml-artifacts-prod-replica`).

2. **Copy object from replica bucket**:
   ```bash
   aws s3 cp \
       s3://ml-artifacts-prod-replica/models/v3.2/model.pkl \
       s3://ml-artifacts-prod/models/v3.2/model.pkl
   ```

3. **Verify restoration**:
   ```bash
   aws s3api head-object --bucket ml-artifacts-prod --key models/v3.2/model.pkl
   ```

---

## Scenario C: No Versioning, No CRR: Restore from External Backup

### Steps

1. **Locate backup** (e.g., in backup bucket, EBS snapshot, or CI/CD artifact store).

2. **Upload backup to S3**:
   ```bash
   aws s3 cp /path/to/backup/model.pkl s3://ml-artifacts-prod/models/v3.2/model.pkl
   ```

3. **Verify restoration**.

---

## Post-Recovery Actions (All Scenarios)

1. **Fix the root cause** (lifecycle policy):
   ```bash
   cat > /tmp/lifecycle-fixed.json << 'EOF'
   {
     "Rules": [
       {
         "ID": "ExpireOldModels",
         "Status": "Enabled",
         "Filter": { "Prefix": "models/" },
         "Expiration": { "Days": 90 }
       }
     ]
   }
   EOF
   aws s3api put-bucket-lifecycle-configuration \
       --bucket ml-artifacts-prod \
       --lifecycle-configuration file:///tmp/lifecycle-fixed.json
   ```

2. **Enable versioning** (if not already):
   ```bash
   aws s3api put-bucket-versioning \
       --bucket ml-artifacts-prod \
       --versioning-configuration Status=Enabled
   ```

3. **Enable MFA Delete** (requires root or MFA-authenticated session):
   ```bash
   aws s3api put-bucket-versioning \
       --bucket ml-artifacts-prod \
       --versioning-configuration Status=Enabled,MFADelete=Enabled \
       --mfa "arn:aws:iam::123456789012:mfa/root 123456"
   ```

4. **Add protective bucket policy** (deny DeleteObject for non-admins):
   ```bash
   cat > /tmp/bucket-policy.json << 'EOF'
   {
     "Version": "2012-10-17",
     "Statement": [
       {
         "Sid": "DenyDeleteForNonAdmins",
         "Effect": "Deny",
         "Principal": "*",
         "Action": ["s3:DeleteObject", "s3:DeleteObjectVersion", "s3:PutLifecycleConfiguration"],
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
   EOF
   aws s3api put-bucket-policy --bucket ml-artifacts-prod --policy file:///tmp/bucket-policy.json
   ```

5. **Restart affected application pods**:
   ```bash
   kubectl rollout restart deployment/recommendation-engine
   ```

6. **Validate application health** (see `04-testing/validation.sh`).