# Root Cause Analysis: Leaked Production API Credential

## 1. Incident Overview
- **Incident Description:** Long-lived production administrative API token leaked in version control.
- **Root Cause Classification:** Hardcoded credentials in source control due to lack of local pre-commit scanning.

## 2. Forensic Investigation & Evidence

### Step 1: Confirm Compromised Token Functionality
Test whether the leaked token currently grants access:
```bash
curl -i -H "Authorization: Bearer prod_adm_991823abf10928" http://localhost:8080/admin/data
```

Sample output:
```text
HTTP/1.1 200 OK
Content-Type: application/json

{"status":"authorized","scope":"admin","data":"Confidential customer records"}
```
The token is active and grants unrestricted access to administrative resources.

### Step 2: Audit Gateway Access Logs During Exposure Window
Inspect the access logs of the API gateway:
```bash
docker logs scenario-auth-gateway 2>&1 | grep "prod_adm_991823abf10928"
```

Sample output:
```text
[2026-11-29T14:22:10Z] [AUDIT] Token prod_adm_991823abf10928 accessed /admin/data (Client: 198.51.100.44) -> 200 OK
[2026-11-29T14:23:45Z] [AUDIT] Token prod_adm_991823abf10928 accessed /admin/data (Client: 203.0.113.89) -> 200 OK
```
The logs prove that external unauthorized clients discovered the token and initiated requests before revocation.

### Step 3: Determine Blast Radius
- The token holds `admin` scope.
- Affected endpoints include `/admin/data` and administrative management routes.

## 3. Contributing Factors
1. Long-lived static bearer tokens used instead of short-lived IAM credentials.
2. Developer workstation lacked pre-commit Git hooks (`gitleaks`).
3. Repository branch protection rules lacked automated secret push rejection.
