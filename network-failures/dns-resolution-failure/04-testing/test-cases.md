# Validation Test Cases: DNS Resolution Failure

| Test ID | Description | Expected Result |
|---|---|---|
| `TC-01` | CoreDNS, API, and client containers running | All 3 containers are running |
| `TC-02` | Authoritative `A` record resolution | `dig +short @172.28.0.10 api.internal.corp` returns `172.28.0.20` |
| `TC-03` | No `SERVFAIL` or forwarding loop in CoreDNS | `dig` status is `NOERROR` |
| `TC-04` | End-to-end HTTP request by hostname | `curl http://api.internal.corp` returns HTTP `200` |
