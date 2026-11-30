#!/usr/bin/env python3
"""
Automated Alertmanager routing tree recovery tool.
Inspects alertmanager.yml, replaces blackhole default receivers with active channels,
issues hot reload via HTTP POST, and tests notification delivery.
Supports dry-run mode.
"""

import argparse
import json
import os
import sys
import time
import urllib.error
import urllib.request


def inspect_and_fix_config(config_path: str, dry_run: bool = False) -> bool:
    if not os.path.exists(config_path):
        print(f"[ERROR] Configuration file not found: {config_path}")
        return False

    with open(config_path, "r") as f:
        content = f.read()

    if "receiver: 'blackhole'" not in content and 'receiver: "blackhole"' not in content:
        print("[INFO] Top-level receiver is not set to blackhole. Checking if valid...")
        return True

    print("[DETECTED] Alertmanager root route uses blackhole receiver. Patching...")
    fixed_content = content.replace("receiver: 'blackhole'", "receiver: 'oncall-webhook'").replace('receiver: "blackhole"', "receiver: 'oncall-webhook'")

    if dry_run:
        print("[DRY-RUN] Would replace blackhole receiver with oncall-webhook.")
        return True

    with open(config_path, "w") as f:
        f.write(fixed_content)
    print(f"[SUCCESS] Patched configuration written to {config_path}")
    return True


def reload_alertmanager(url: str, dry_run: bool = False) -> bool:
    reload_url = f"{url}/-/reload"
    if dry_run:
        print(f"[DRY-RUN] Would send POST request to {reload_url}")
        return True

    print(f"Triggering hot reload via POST {reload_url}...")
    req = urllib.request.Request(reload_url, data=b"", method="POST")
    try:
        with urllib.request.urlopen(req, timeout=3.0) as resp:
            if resp.status == 200:
                print("[SUCCESS] Alertmanager accepted new configuration.")
                return True
    except Exception as e:
        print(f"[ERROR] Reload request failed: {e}")
        return False
    return False


def verify_canary_alert(alertmanager_url: str, receiver_url: str) -> bool:
    print("Dispatching canary alert to verify delivery pipeline...")
    alert_payload = [{
        "labels": {
            "alertname": "AutomatedRecoveryCanary",
            "severity": "critical",
            "service": "pipeline-validator"
        },
        "annotations": {
            "summary": "Validation canary from automated recovery tool"
        }
    }]

    alerts_endpoint = f"{alertmanager_url}/api/v2/alerts"
    req = urllib.request.Request(
        alerts_endpoint,
        data=json.dumps(alert_payload).encode("utf-8"),
        headers={"Content-Type": "application/json"},
        method="POST"
    )

    try:
        with urllib.request.urlopen(req, timeout=3.0) as resp:
            if resp.status not in (200, 202):
                print(f"[ERROR] Failed to submit alert: status {resp.status}")
                return False
    except Exception as e:
        print(f"[ERROR] Failed to contact Alertmanager: {e}")
        return False

    print("Waiting 3 seconds for notification dispatch...")
    time.sleep(3)

    try:
        with urllib.request.urlopen(f"{receiver_url}/alerts", timeout=3.0) as resp:
            data = json.loads(resp.read().decode("utf-8"))
            for batch in data:
                for alert in batch.get("alerts", []):
                    if alert.get("labels", {}).get("alertname") == "AutomatedRecoveryCanary":
                        print("[PASS] Canary notification confirmed received by webhook endpoint!")
                        return True
    except Exception as e:
        print(f"[ERROR] Could not check receiver: {e}")
        return False

    print("[FAIL] Canary alert was not received by webhook receiver.")
    return False


def main():
    parser = argparse.ArgumentParser(description="Automated Alertmanager Route Recovery Tool")
    parser.add_argument("--config", default="01-simulation/alertmanager.yml", help="Path to alertmanager.yml")
    parser.add_argument("--alertmanager-url", default="http://localhost:9093", help="Alertmanager base URL")
    parser.add_argument("--receiver-url", default="http://localhost:5001", help="Mock receiver base URL")
    parser.add_argument("--dry-run", action="store_true", help="Preview recovery without modifying files")

    args = parser.parse_args()

    if not inspect_and_fix_config(args.config, dry_run=args.dry_run):
        sys.exit(1)

    if not reload_alertmanager(args.alertmanager_url, dry_run=args.dry_run):
        sys.exit(1)

    if not args.dry_run:
        if not verify_canary_alert(args.alertmanager_url, args.receiver_url):
            sys.exit(1)

    print("[COMPLETED] Alertmanager route recovery finished successfully.")
    sys.exit(0)


if __name__ == "__main__":
    main()
