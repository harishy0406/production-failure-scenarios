#!/usr/bin/env bash
# Sandbox Teardown: removes container and deletes mounted run artifacts.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "Tearing down simulation container..."
docker compose down --remove-orphans

echo "Cleaning up volume directory..."
rm -rf "${SCRIPT_DIR:?}/run"

echo "Teardown complete."
