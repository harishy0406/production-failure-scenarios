#!/usr/bin/env bash
# Sandbox Teardown: restores healthy Corefile and removes containers and network.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "Tearing down DNS failure simulation..."
cp coredns/Corefile.healthy coredns/Corefile
docker compose down --remove-orphans

echo "Teardown complete."
