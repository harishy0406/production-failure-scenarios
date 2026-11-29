# Test Cases: Leaked API Credential Containment

## Acceptance Criteria
Following token revocation and rotation, the security posture must satisfy these checks:

| Test ID | Objective | Procedure | Expected Result |
|---|---|---|---|
| TC-01 | Gateway Health | `curl http://localhost:8080/health` | HTTP 200 with status "healthy" |
| TC-02 | Compromised Token Invalidation | `curl -H "Authorization: Bearer prod_adm_991823abf10928"` | HTTP 401 Unauthorized |
| TC-03 | Active Token Verification | Query `/admin/data` with newly provisioned token | HTTP 200 OK with authorized payload |
| TC-04 | Audit Log Rejection Event | `docker logs scenario-auth-gateway` | Rejection log with masked token recorded |
| TC-05 | No Token Request Rejection | `curl http://localhost:8080/admin/data` | HTTP 401 Unauthorized |
