#!/usr/bin/env bash
# Simulates the credential leak event and unauthorized access attempts.
set -euo pipefail

CONTAINER_NAME="scenario-auth-gateway"
LEAKED_TOKEN="prod_adm_991823abf10928"

echo "=== [WARNING] Simulating Production API Token Leak Incident ==="

if ! grep -q "^${CONTAINER_NAME}$" < <(docker ps --format '{{.Names}}'); then
    echo "Error: Container ${CONTAINER_NAME} is not running. Execute setup.sh first."
    exit 1
fi

echo "Alert triggered: Secret scanner identified token in public repository commit!"
echo "Leaked Token: $LEAKED_TOKEN"

echo "Simulating unauthorized client request using the leaked token..."
curl -i -s -H "Authorization: Bearer ${LEAKED_TOKEN}" http://localhost:8080/admin/data

echo ""
echo "Recent gateway audit logs:"
docker logs --tail 4 "$CONTAINER_NAME"

echo "=== [INCIDENT CONFIRMED] Leaked token is active and granting access. Outage/exposure active. ==="
