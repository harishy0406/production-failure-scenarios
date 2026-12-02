#!/usr/bin/env bash
# Sandbox Teardown: stops and removes the worker container.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "Tearing down OOM-kill simulation..."
docker compose down --remove-orphans

echo "Teardown complete."
