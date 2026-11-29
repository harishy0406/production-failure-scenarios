# Manual Recovery Runbook: Leaked API Credential

**Target Service:** Authentication Gateway (`scenario-auth-gateway`)  
**Target Token Store:** `01-simulation/tokens.json`  
**Compromised Token:** `prod_adm_991823abf10928`

---

## Step 1: Emergency Token Invalidation
Immediately revoke the compromised token in the token store so it cannot be used for any further requests:

Open `01-simulation/tokens.json` and change the status of `prod_adm_991823abf10928` from `"active"` to `"revoked"`.

Alternatively, use Python:
```bash
python3 -c "import json; f='01-simulation/tokens.json'; data=json.load(open(f)); data['prod_adm_991823abf10928']['status']='revoked'; json.dump(data, open(f,'w'), indent=2)"
```

---

## Step 2: Provision a Secure Replacement Token
Generate a cryptographically random replacement token:
```bash
NEW_TOKEN="prod_adm_$(openssl rand -hex 12)"
echo "Generated replacement token: $NEW_TOKEN"
```

Add the new token to `01-simulation/tokens.json`:
```json
{
  "prod_adm_991823abf10928": {
    "owner": "admin_service",
    "scope": "admin",
    "status": "revoked"
  },
  "<NEW_TOKEN>": {
    "owner": "admin_service",
    "scope": "admin",
    "status": "active"
  }
}
```

---

## Step 3: Verify Revocation and Replacement
1. Verify the leaked token is now rejected:
   ```bash
   curl -i -H "Authorization: Bearer prod_adm_991823abf10928" http://localhost:8080/admin/data
   ```
   Expected response: `HTTP/1.1 401 Unauthorized`

2. Verify the new token is accepted:
   ```bash
   curl -i -H "Authorization: Bearer <NEW_TOKEN>" http://localhost:8080/admin/data
   ```
   Expected response: `HTTP/1.1 200 OK`

---

## Step 4: Audit Forensic Review
Extract all external calls that used the compromised token during the exposure window:
```bash
docker logs scenario-auth-gateway 2>&1 | grep "prod_adm_991823abf10928"
```
Report identified IP addresses and timestamps to the security incident team.
