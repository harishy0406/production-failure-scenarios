#!/usr/bin/env python3
"""
Automated credential rotation tool.
Atomically revokes a compromised token, provisions a cryptographically secure
replacement, updates the token store, and verifies the containment state.
Supports dry-run mode.
"""

import argparse
import json
import os
import secrets
import sys
import urllib.error
import urllib.request


def load_tokens(filepath: str) -> dict:
    if not os.path.exists(filepath):
        return {}
    with open(filepath, "r") as f:
        return json.load(f)


def save_tokens(filepath: str, data: dict, dry_run: bool = False):
    if dry_run:
        print(f"[DRY-RUN] Would write updated token store to {filepath}")
        return
    with open(filepath, "w") as f:
        json.dump(data, f, indent=2)
    print(f"[SUCCESS] Updated token store saved to {filepath}")


def rotate_token(tokens_file: str, leaked_token: str, dry_run: bool = False) -> str:
    tokens = load_tokens(tokens_file)

    if leaked_token in tokens:
        print(f"[REVOKE] Marking token '{leaked_token}' as revoked...")
        tokens[leaked_token]["status"] = "revoked"
    else:
        print(f"[WARN] Leaked token '{leaked_token}' not in store. Registering as revoked...")
        tokens[leaked_token] = {"owner": "unknown", "scope": "none", "status": "revoked"}

    new_token = f"prod_adm_{secrets.token_hex(12)}"
    print(f"[PROVISION] Generated replacement token: {new_token}")

    tokens[new_token] = {
        "owner": "admin_service",
        "scope": "admin",
        "status": "active"
    }

    save_tokens(tokens_file, tokens, dry_run=dry_run)
    return new_token


def test_token(url: str, token: str) -> int:
    req = urllib.request.Request(url, headers={"Authorization": f"Bearer {token}"})
    try:
        with urllib.request.urlopen(req, timeout=3.0) as resp:
            return resp.status
    except urllib.error.HTTPError as e:
        return e.code
    except Exception as e:
        print(f"[ERROR] Connection failed: {e}")
        return 0


def main():
    parser = argparse.ArgumentParser(description="Emergency API Token Rotation Tool")
    parser.add_argument("--tokens-file", default="01-simulation/tokens.json", help="Path to tokens.json")
    parser.add_argument("--leaked-token", default="prod_adm_991823abf10928", help="Leaked token to revoke")
    parser.add_argument("--gateway-url", default="http://localhost:8080/admin/data", help="Target API endpoint")
    parser.add_argument("--dry-run", action="store_true", help="Preview rotation without modifying files")

    args = parser.parse_args()

    new_token = rotate_token(args.tokens_file, args.leaked_token, dry_run=args.dry_run)

    if not args.dry_run:
        print("\nVerifying containment against live gateway...")
        old_status = test_token(args.gateway_url, args.leaked_token)
        print(f"Old token HTTP status: {old_status} (Expected: 401)")

        new_status = test_token(args.gateway_url, new_token)
        print(f"New token HTTP status: {new_status} (Expected: 200)")

        if old_status == 401 and new_status == 200:
            print("[PASS] Containment verified. Old token revoked and new token functional.")
            sys.exit(0)
        else:
            print("[FAIL] Verification failed. Check gateway logs.")
            sys.exit(1)

    sys.exit(0)


if __name__ == "__main__":
    main()
