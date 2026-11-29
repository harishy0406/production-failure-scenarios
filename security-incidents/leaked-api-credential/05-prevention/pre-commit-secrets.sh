#!/usr/bin/env bash
# Git pre-commit hook template to scan staged files for sensitive tokens and private keys.
set -euo pipefail

echo "Running pre-commit secret detection scanner..."

# Patterns representing common credentials
PATTERNS="prod_adm_|BEGIN RSA PRIVATE KEY|BEGIN PRIVATE KEY|AKIA[0-9A-Z]{16}|ghp_[0-9a-zA-Z]{36}"

# Check staged diff for secret patterns
SUSPECT_LINES=$(git diff --cached --unified=0 | grep -E "^\+[[:space:]]*.*(${PATTERNS})" || true)

if [ -n "$SUSPECT_LINES" ]; then
    echo ""
    echo "[SECURITY ALERT] Potential secret or private key detected in staged diff:"
    echo "$SUSPECT_LINES"
    echo ""
    echo "Commit rejected. Remove hardcoded secrets or use environment variables."
    exit 1
fi

echo "[OK] No secret patterns found in staged changes."
exit 0
