#!/usr/bin/env bash
# Sandbox Teardown: stops and removes the PostgreSQL container and tmpfs mount.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "Tearing down PostgreSQL disk-full simulation..."
docker compose down -v --remove-orphans

echo "Teardown complete."
