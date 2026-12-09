# Root Cause Analysis: S3 Bucket Object Deletion

## Incident Timeline

| Time (UTC) | Event |
|---|---|
| 14:15 | CI/CD pipeline applies updated lifecycle policy to `ml-artifacts-prod` bucket. Policy contains `Expiration: { Days: 1 }` (intended: 90). |
| 14:16 | S3 Lifecycle Evaluation runs (typically once daily). Policy matches `models/v3.2/*` prefix. |
| 14:17 | Object `models/v3.2/model.pkl` permanently deleted (versioning disabled). |
| 14:22 | `recommendation-engine` pod restarts (routine scaling), attempts to load `model.pkl` from S3. |
| 14:22 | Application logs `NoSuchKey: The specified key does not exist.` and crashes. |
| 14:23 | Kubernetes marks pod `CrashLoopBackOff`. Downstream services receive 5xx. |
| 14:25 | On-call alerted via PagerDuty: `RecommendationEngineDown`. |
| 14:30 | Engineer confirms object missing via `aws s3 ls s3://ml-artifacts-prod/models/v3.2/`. |
| 14:32 | Engineer checks lifecycle config, discovers `Days: 1` error. |
| 14:35 | Engineer checks versioning status: `Status: Suspended`. |
| 14:40 | No CRR configured. Recovery requires rebuilding model from training pipeline (45 min). |

## Root Cause

**Primary Cause**: Lifecycle policy misconfiguration: `Expiration.Days` set to `1` instead of `90`.

**Contributing Factors**:
1. **Versioning disabled** on bucket `ml-artifacts-prod`. No delete marker created; object permanently gone.
2. **No Cross-Region Replication (CRR)** configured. No replica to restore from.
3. **No CI validation** for lifecycle policy JSON before apply.
4. **No bucket policy** denying `DeleteObject` / `PutLifecycleConfiguration` for non-admin roles.

## Evidence

### Application Error Logs
```text
2024-01-15T14:22:11.045Z ERROR [recommendation-engine] Failed to load model from s3://ml-artifacts-prod/models/v3.2/model.pkl
botocore.errorfactory.NoSuchKey: An error occurred (NoSuchKey) when calling the GetObject operation: The specified key does not exist.
```

### S3 Lifecycle Configuration (Faulty)
```json
{
  "Rules": [
    {
      "ID": "ExpireOldModels",
      "Status": "Enabled",
      "Filter": { "Prefix": "models/" },
      "Expiration": { "Days": 1 }
    }
  ]
}
```

### Bucket Versioning Status
```bash
$ aws s3api get-bucket-versioning --bucket ml-artifacts-prod
{
  "Status": "Suspended"
}
```

### CloudTrail Event (Lifecycle Deletion)
```json
{
  "eventTime": "2024-01-15T14:17:03Z",
  "eventName": "DeleteObject",
  "eventSource": "s3.amazonaws.com",
  "requestParameters": {
    "bucketName": "ml-artifacts-prod",
    "key": "models/v3.2/model.pkl"
  },
  "userIdentity": {
    "type": "AWSService",
    "invokedBy": "s3.amazonaws.com"
  }
}
```

## Corrective Actions Taken

1. **Immediate**: Corrected lifecycle policy `Expiration.Days` from `1` to `90`.
2. **Short-term**: Enabled versioning on `ml-artifacts-prod`.
3. **Short-term**: Configured CRR to `ml-artifacts-prod-replica` in `us-west-2`.
4. **Long-term**: Added CI/CD validation step for lifecycle policies (schema + max-days check).
5. **Long-term**: Added bucket policy denying `DeleteObject` and `PutLifecycleConfiguration` for non-admin principals.
6. **Long-term**: Enabled S3 Access Logs and CloudTrail data events for all critical buckets.