#!/usr/bin/env python3
"""
Automated S3 Object Recovery Tool

Detects missing objects in a bucket, attempts recovery via:
1. Delete marker removal (if versioning enabled)
2. Cross-region replication copy (if CRR configured)
3. External backup restoration (placeholder)

Supports --dry-run for safe preview.
"""

import argparse
import json
import sys
import subprocess
from typing import Optional, List, Dict, Any
from dataclasses import dataclass
from enum import Enum


class RecoveryMethod(Enum):
    VERSIONING = "versioning_delete_marker"
    CRR = "cross_region_replication"
    BACKUP = "external_backup"
    NONE = "no_recovery_possible"


@dataclass
class RecoveryPlan:
    bucket: str
    key: str
    method: RecoveryMethod
    details: str
    replica_bucket: Optional[str] = None
    delete_marker_version: Optional[str] = None


def run_aws_cmd(args: List[str], endpoint: str = "") -> Dict[str, Any]:
    """Run AWS CLI command and return parsed JSON."""
    cmd = ["aws"]
    if endpoint:
        cmd.extend(["--endpoint-url", endpoint])
    cmd.extend(args)
    cmd.extend(["--output", "json"])
    result = subprocess.run(cmd, capture_output=True, text=True)
    if result.returncode != 0:
        raise RuntimeError(f"AWS CLI failed: {result.stderr}")
    return json.loads(result.stdout) if result.stdout.strip() else {}


def check_object_exists(bucket: str, key: str, endpoint: str) -> bool:
    """Check if object exists (HEAD request)."""
    try:
        run_aws_cmd(["s3api", "head-object", "--bucket", bucket, "--key", key], endpoint)
        return True
    except RuntimeError:
        return False


def get_bucket_versioning(bucket: str, endpoint: str) -> str:
    """Get bucket versioning status."""
    result = run_aws_cmd(["s3api", "get-bucket-versioning", "--bucket", bucket], endpoint)
    return result.get("Status", "Suspended")


def get_bucket_replication(bucket: str, endpoint: str) -> Optional[str]:
    """Get CRR destination bucket if configured."""
    try:
        result = run_aws_cmd(["s3api", "get-bucket-replication", "--bucket", bucket], endpoint)
        rules = result.get("ReplicationConfiguration", {}).get("Rules", [])
        for rule in rules:
            if rule.get("Status") == "Enabled":
                dest = rule.get("Destination", {})
                bucket_arn = dest.get("Bucket", "")
                if bucket_arn:
                    return bucket_arn.split(":::")[-1]
    except RuntimeError:
        pass
    return None


def find_delete_marker(bucket: str, key: str, endpoint: str) -> Optional[str]:
    """Find delete marker version ID for a key."""
    result = run_aws_cmd(["s3api", "list-object-versions", "--bucket", bucket, "--prefix", key], endpoint)
    for marker in result.get("DeleteMarkers", []):
        if marker.get("Key") == key and marker.get("IsLatest"):
            return marker.get("VersionId")
    return None


def list_missing_objects(bucket: str, prefix: str, endpoint: str) -> List[str]:
    """List objects that should exist but are missing (simulate by checking known prefixes)."""
    # In real scenario, you'd compare against a manifest or expected inventory
    # Here we just check the prefix for any objects
    result = run_aws_cmd(["s3api", "list-objects-v2", "--bucket", bucket, "--prefix", prefix], endpoint)
    existing = {obj["Key"] for obj in result.get("Contents", [])}

    # For simulation, we know what we expect
    expected = [
        f"{prefix}model.pkl",
        f"{prefix}config.yaml",
    ]
    return [key for key in expected if key not in existing]


def create_recovery_plan(bucket: str, key: str, endpoint: str) -> RecoveryPlan:
    """Determine best recovery method for a missing object."""
    versioning = get_bucket_versioning(bucket, endpoint)
    replica_bucket = get_bucket_replication(bucket, endpoint)

    if versioning == "Enabled":
        delete_marker_version = find_delete_marker(bucket, key, endpoint)
        if delete_marker_version:
            return RecoveryPlan(
                bucket=bucket,
                key=key,
                method=RecoveryMethod.VERSIONING,
                details=f"Delete marker found: {delete_marker_version}",
                delete_marker_version=delete_marker_version,
            )

    if replica_bucket:
        # Check if object exists in replica
        if check_object_exists(replica_bucket, key, endpoint):
            return RecoveryPlan(
                bucket=bucket,
                key=key,
                method=RecoveryMethod.CRR,
                details=f"Object exists in replica bucket: {replica_bucket}",
                replica_bucket=replica_bucket,
            )

    return RecoveryPlan(
        bucket=bucket,
        key=key,
        method=RecoveryMethod.NONE,
        details="No versioning, no CRR, no backup configured",
    )


def execute_recovery(plan: RecoveryPlan, endpoint: str, dry_run: bool) -> bool:
    """Execute the recovery plan."""
    if plan.method == RecoveryMethod.VERSIONING:
        if dry_run:
            print(f"[DRY RUN] Would delete delete marker {plan.delete_marker_version} for {plan.key}")
            return True
        cmd = [
            "aws", "--endpoint-url", endpoint,
            "s3api", "delete-object",
            "--bucket", plan.bucket,
            "--key", plan.key,
            "--version-id", plan.delete_marker_version
        ]
        subprocess.run(cmd, check=True)
        print(f"Restored {plan.key} via delete marker removal")
        return True

    elif plan.method == RecoveryMethod.CRR:
        if dry_run:
            print(f"[DRY RUN] Would copy {plan.key} from replica {plan.replica_bucket} to {plan.bucket}")
            return True
        cmd = [
            "aws", "--endpoint-url", endpoint,
            "s3", "cp",
            f"s3://{plan.replica_bucket}/{plan.key}",
            f"s3://{plan.bucket}/{plan.key}"
        ]
        subprocess.run(cmd, check=True)
        print(f"Restored {plan.key} from CRR replica {plan.replica_bucket}")
        return True

    elif plan.method == RecoveryMethod.BACKUP:
        print(f"Backup restoration not automated - manual intervention required for {plan.key}")
        return False

    else:
        print(f"No recovery possible for {plan.key}: {plan.details}")
        return False


def verify_restoration(bucket: str, key: str, endpoint: str) -> bool:
    """Verify object exists after recovery."""
    return check_object_exists(bucket, key, endpoint)


def main():
    parser = argparse.ArgumentParser(description="Automated S3 Object Recovery")
    parser.add_argument("--bucket", required=True, help="S3 bucket name")
    parser.add_argument("--prefix", default="models/v3.2/", help="Object prefix to check")
    parser.add_argument("--endpoint", default="http://localhost:4566", help="S3 endpoint (LocalStack)")
    parser.add_argument("--dry-run", action="store_true", help="Preview recovery actions without executing")
    parser.add_argument("--keys", nargs="*", help="Specific keys to recover (overrides prefix scan)")
    args = parser.parse_args()

    print(f"=== S3 Object Recovery Tool ===")
    print(f"Bucket: {args.bucket}")
    print(f"Prefix: {args.prefix}")
    print(f"Endpoint: {args.endpoint}")
    print(f"Dry Run: {args.dry_run}")
    print()

    # Determine which keys to check
    if args.keys:
        missing_keys = args.keys
    else:
        print("Scanning for missing objects...")
        missing_keys = list_missing_objects(args.bucket, args.prefix, args.endpoint)

    if not missing_keys:
        print("No missing objects detected. All objects present.")
        return 0

    print(f"Found {len(missing_keys)} missing object(s):")
    for key in missing_keys:
        print(f"  - {key}")
    print()

    # Create and execute recovery plans
    all_success = True
    for key in missing_keys:
        print(f"--- Processing {key} ---")
        plan = create_recovery_plan(args.bucket, key, args.endpoint)
        print(f"Recovery method: {plan.method.value}")
        print(f"Details: {plan.details}")

        success = execute_recovery(plan, args.endpoint, args.dry_run)
        if success and not args.dry_run:
            if verify_restoration(args.bucket, key, args.endpoint):
                print(f"Verification: PASSED")
            else:
                print(f"Verification: FAILED")
                all_success = False
        elif not success:
            all_success = False
        print()

    if args.dry_run:
        print("=== DRY RUN COMPLETE ===")
        print("Run without --dry-run to execute recovery.")
    elif all_success:
        print("=== RECOVERY COMPLETE: All objects restored ===")
    else:
        print("=== RECOVERY PARTIAL: Some objects could not be restored ===")
        return 1

    return 0


if __name__ == "__main__":
    sys.exit(main())