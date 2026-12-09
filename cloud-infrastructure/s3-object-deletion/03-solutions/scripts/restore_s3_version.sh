#!/usr/bin/env bash
# Restore S3 object from version history (delete marker removal).
# Usage: ./restore_s3_version.sh <bucket> <key> [--dry-run]
set -euo pipefail

ENDPOINT_ARGS=()
if [[ "${1:-}" == "--endpoint" ]]; then
    ENDPOINT_ARGS=("--endpoint-url=$2")
    shift 2
fi

BUCKET="${1:-}"
KEY="${2:-}"
DRY_RUN="${3:-}"

if [[ -z "$BUCKET" || -z "$KEY" ]]; then
    echo "Usage: $0 [--endpoint <url>] <bucket> <key> [--dry-run]"
    exit 1
fi

echo "=== Finding delete marker for $KEY in $BUCKET ==="
VERSIONS_JSON=$(aws "${ENDPOINT_ARGS[@]}" s3api list-object-versions --bucket "$BUCKET" --prefix "$KEY" --output json)

DELETE_MARKER_VERSION=$(echo "$VERSIONS_JSON" | jq -r --arg key "$KEY" '
    .DeleteMarkers[] | select(.Key == $key and .IsLatest == true) | .VersionId
')

if [[ -z "$DELETE_MARKER_VERSION" || "$DELETE_MARKER_VERSION" == "null" ]]; then
    echo "No delete marker found for $KEY (object may not be deleted or versioning not enabled)"
    exit 1
fi

echo "Found delete marker version: $DELETE_MARKER_VERSION"

if [[ "$DRY_RUN" == "--dry-run" ]]; then
    echo "[DRY RUN] Would delete delete marker to restore previous version"
    exit 0
fi

echo "=== Deleting delete marker to restore object ==="
aws "${ENDPOINT_ARGS[@]}" s3api delete-object \
    --bucket "$BUCKET" \
    --key "$KEY" \
    --version-id "$DELETE_MARKER_VERSION"

echo "=== Verifying restoration ==="
aws "${ENDPOINT_ARGS[@]}" s3api head-object --bucket "$BUCKET" --key "$KEY"

echo "Restoration complete."