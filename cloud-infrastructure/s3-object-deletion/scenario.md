# Detailed Scenario Narrative: S3 Bucket Object Deletion

## Context
At 14:22 UTC, the `recommendation-engine` service began returning `500 Internal Server Error` to downstream consumers. The service loads a trained ML model artifact (`models/v3.2/model.pkl`) from S3 at startup and caches it in memory. A scheduled CI/CD pipeline had applied a new lifecycle policy to the `ml-artifacts-prod` bucket with an `Expiration` rule set to 1 day instead of the intended 90 days. Overnight, the lifecycle policy executed and permanently deleted the model artifact (versioning was not enabled on this bucket).

## Why Objects Disappear
S3 object deletion occurs through several common vectors:

1. **Accidental Manual Deletion**: Engineer runs `aws s3 rm s3://bucket/prefix --recursive` against the wrong bucket or prefix.
2. **Lifecycle Policy Misconfiguration**: An `Expiration` rule with too few days, or a `NoncurrentVersionExpiration` that removes non-current versions prematurely.
3. **Application Bug**: A script with a logic error issues `DeleteObjects` on a broad prefix (e.g., missing a guard condition).
4. **Malicious or Compromised Credentials**: Leaked IAM keys used to delete objects.

When versioning is **disabled** (the default):
- `DeleteObject` permanently removes the object. No recovery via S3 API.
- Recovery requires external backups (Cross-Region Replication, S3 Batch Replication, or point-in-time backups).

When versioning is **enabled**:
- `DeleteObject` creates a **delete marker** (a zero-byte object with a version ID).
- The previous version remains intact and can be restored by deleting the delete marker.

## Investigation Path
1. Confirm the object is missing:
   ```bash
   aws s3api head-object --bucket ml-artifacts-prod --key models/v3.2/model.pkl
   # Returns 404 Not Found
   ```

2. Check if versioning is enabled:
   ```bash
   aws s3api get-bucket-versioning --bucket ml-artifacts-prod
   ```

3. If versioned, list object versions to find delete marker:
   ```bash
   aws s3api list-object-versions --bucket ml-artifacts-prod --prefix models/v3.2/
   ```

4. Check lifecycle configuration:
   ```bash
   aws s3api get-bucket-lifecycle-configuration --bucket ml-artifacts-prod
   ```

5. Check CloudTrail for `DeleteObject` or `DeleteObjects` events:
   ```bash
   aws cloudtrail lookup-events --lookup-attributes AttributeKey=EventName,AttributeValue=DeleteObject --start-time 2024-01-15T00:00:00Z
   ```

## Resolution
If versioning enabled: Remove the delete marker to restore the previous version.
If versioning disabled but CRR enabled: Copy object from replica bucket.
If neither: Restore from external backup or rebuild artifact.
Then fix the lifecycle policy and enable versioning + MFA Delete.