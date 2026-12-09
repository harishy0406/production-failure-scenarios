# Test Cases: S3 Object Deletion Recovery

## Test Case 1: Versioning-Enabled Recovery (Delete Marker Removal)

**Setup**: Bucket with versioning enabled, object deleted (delete marker created).

**Steps**:
1. Enable versioning on test bucket.
2. Upload test object.
3. Delete object (creates delete marker).
4. Run recovery tool with `--dry-run`.
5. Run recovery tool live.
6. Verify object restored.

**Expected**: Object restored, `head-object` succeeds, content matches original.

---

## Test Case 2: CRR-Based Recovery (Versioning Disabled)

**Setup**: Source bucket with CRR to replica bucket, versioning disabled on source.

**Steps**:
1. Configure CRR from source to replica bucket.
2. Upload object to source (replicates to replica).
3. Delete object from source.
4. Run recovery tool.
5. Verify object copied from replica to source.

**Expected**: Object restored from replica, `head-object` succeeds.

---

## Test Case 3: No Recovery Possible (No Versioning, No CRR)

**Setup**: Bucket without versioning, no CRR, object deleted.

**Steps**:
1. Ensure versioning suspended, no replication.
2. Upload and delete object.
3. Run recovery tool.

**Expected**: Tool reports "No recovery possible", exits with non-zero.

---

## Test Case 4: Lifecycle Policy Validation (Prevention)

**Setup**: CI/CD pipeline with lifecycle policy JSON.

**Steps**:
1. Submit policy with `Expiration.Days: 1` (too low).
2. Run validation script.
3. Submit policy with `Expiration.Days: 90`.
4. Run validation script.

**Expected**: First fails validation; second passes.

---

## Test Case 5: Bucket Policy Enforcement (Prevention)

**Setup**: Bucket with deny policy for non-admin `DeleteObject`.

**Steps**:
1. Apply bucket policy denying `DeleteObject` for non-admin principals.
2. Attempt deletion with non-admin credentials.
3. Attempt deletion with admin credentials.

**Expected**: Non-admin deletion fails with AccessDenied; admin succeeds.

---

## Test Case 6: End-to-End Simulation

**Steps**:
1. Run `./01-simulation/setup.sh`
2. Run `./01-simulation/populate-bucket.sh`
3. Run `./01-simulation/reproduce-failure.sh`
4. Run `python3 03-solutions/automated-recovery/recover_s3_objects.py --dry-run`
5. Run `python3 03-solutions/automated-recovery/recover_s3_objects.py`
6. Run `./04-testing/validation.sh`
7. Run `./01-simulation/teardown.sh`

**Expected**: All steps pass, validation confirms object restored.