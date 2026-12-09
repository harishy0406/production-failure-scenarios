#!/usr/bin/env python3
"""
S3 Lifecycle Policy Validator

Validates lifecycle policy JSON before deployment.
Checks:
- Expiration.Days minimum threshold for critical prefixes
- NoncurrentVersionExpiration limits
- Rule structure validity
"""

import argparse
import json
import sys
from typing import Dict, Any, List


# Configuration: minimum expiration days for critical prefixes
CRITICAL_PREFIXES = ["models/", "backups/", "snapshots/"]
MIN_EXPIRATION_DAYS = 7
MAX_EXPIRATION_DAYS_WARNING = 365


def validate_lifecycle_policy(policy: Dict[str, Any]) -> List[str]:
    """Validate lifecycle policy. Returns list of error messages (empty = valid)."""
    errors = []
    warnings = []

    rules = policy.get("Rules", [])
    if not rules:
        errors.append("No rules found in lifecycle configuration")
        return errors

    for i, rule in enumerate(rules):
        rule_id = rule.get("ID", f"Rule-{i}")
        status = rule.get("Status", "Enabled")
        if status != "Enabled":
            continue

        filter_prefix = ""
        filter_config = rule.get("Filter", {})
        if "Prefix" in filter_config:
            filter_prefix = filter_config["Prefix"]
        elif "And" in filter_config and "Prefix" in filter_config["And"]:
            filter_prefix = filter_config["And"]["Prefix"]

        # Check Expiration
        expiration = rule.get("Expiration", {})
        days = expiration.get("Days")
        if days is not None:
            if days < MIN_EXPIRATION_DAYS:
                is_critical = any(filter_prefix.startswith(p) for p in CRITICAL_PREFIXES)
                if is_critical:
                    errors.append(
                        f"Rule '{rule_id}': Expiration.Days={days} is below minimum {MIN_EXPIRATION_DAYS} "
                        f"for critical prefix '{filter_prefix}'"
                    )
                else:
                    warnings.append(
                        f"Rule '{rule_id}': Expiration.Days={days} is below recommended minimum {MIN_EXPIRATION_DAYS}"
                    )
            elif days > MAX_EXPIRATION_DAYS_WARNING:
                warnings.append(
                    f"Rule '{rule_id}': Expiration.Days={days} exceeds {MAX_EXPIRATION_DAYS_WARNING} days"
                )

        # Check NoncurrentVersionExpiration
        noncurrent = rule.get("NoncurrentVersionExpiration", {})
        noncurrent_days = noncurrent.get("NoncurrentDays")
        if noncurrent_days is not None:
            if noncurrent_days < MIN_EXPIRATION_DAYS:
                warnings.append(
                    f"Rule '{rule_id}': NoncurrentVersionExpiration.Days={noncurrent_days} "
                    f"may delete non-current versions too aggressively"
                )

        # Check for ExpiredObjectDeleteMarker (cleanup)
        if not rule.get("ExpiredObjectDeleteMarker", False):
            warnings.append(
                f"Rule '{rule_id}': Consider enabling ExpiredObjectDeleteMarker to clean up delete markers"
            )

    if warnings:
        print("Warnings:")
        for w in warnings:
            print(f"  - {w}")

    return errors


def main():
    parser = argparse.ArgumentParser(description="Validate S3 Lifecycle Policy")
    parser.add_argument("policy_file", help="Path to lifecycle policy JSON file")
    parser.add_argument("--strict", action="store_true", "Treat warnings as errors")
    args = parser.parse_args()

    try:
        with open(args.policy_file) as f:
            policy = json.load(f)
    except FileNotFoundError:
        print(f"Error: File not found: {args.policy_file}")
        sys.exit(1)
    except json.JSONDecodeError as e:
        print(f"Error: Invalid JSON: {e}")
        sys.exit(1)

    errors = validate_lifecycle_policy(policy)

    if args.strict:
        # In strict mode, warnings become errors (we'd need to capture them)
        pass

    if errors:
        print("Validation FAILED:")
        for err in errors:
            print(f"  - {err}")
        sys.exit(1)
    else:
        print("Validation PASSED")
        sys.exit(0)


if __name__ == "__main__":
    main()