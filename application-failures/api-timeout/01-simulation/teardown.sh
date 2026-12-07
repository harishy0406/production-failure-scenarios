#!/usr/bin/env bash
# Sandbox Teardown: stops and removes simulation containers.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "Tearing down API timeout simulation..."
docker compose down --remove-orphans

echo "Teardown complete."
