# Detailed Scenario Narrative: Leaked Production API Credential

## Context
At 14:22 UTC, the Security Operations Center (SOC) received an automated alert from a Git secret scanning service:
```text
[ALERT] High-entropy secret detected in commit 4f8a12c on branch main:
Pattern: Production Admin API Bearer Token
Token ID: prod_adm_991823abf10928
File: scripts/sync_data.sh
```

A developer hardcoded an administrative API token into an internal script for quick debugging and pushed the branch to a shared repository.

Within 90 seconds, multiple unknown IP addresses from public cloud ranges began sending requests to the API gateway using the exposed token.

## The Exposure Window Dilemma
When a credential is leaked in production, operators face a critical trade-off:
1. **Immediate Revocation:** Invalidate the key immediately. This protects against unauthorized access, but if production services share this key, it causes an immediate outage for legitimate workloads.
2. **Atomic Rotation:** Generate a replacement credential first, distribute it to legitimate callers, and then revoke the compromised key.
3. **Audit and Containment:** Review gateway access logs between the commit timestamp and revocation timestamp to determine if unauthorized data exfiltration occurred.

## Investigation Path
1. Verify the leaked token against the live API gateway:
   ```bash
   curl -s -o /dev/null -w "%{http_code}\n" -H "Authorization: Bearer <LEAKED_TOKEN>" http://localhost:8080/admin/data
   ```
2. Inspect access logs for queries using the compromised token:
   ```bash
   docker logs scenario-auth-gateway | grep "prod_adm_991823abf10928"
   ```
3. Extract caller IP addresses, timestamps, and requested endpoints.

## Resolution
Revoke the compromised token immediately in the gateway token store, trigger a hot reload, issue a replacement token to legitimate callers, and confirm the compromised token now returns HTTP 401 Unauthorized.
