# Validation Test Cases: Out Of Memory (OOM) Kill

| Test ID | Description | Expected Result |
|---|---|---|
| `TC-01` | Container state & `/health` endpoint | Container is running, `OOMKilled=false`, HTTP 200 on `/health` |
| `TC-02` | Bounded cache enforcement | `max_cache_items` in `/health` is greater than `0` |
| `TC-03` | Sustained `/ingest` load test | Sending 10x 8MB requests (80MB total > 64MB limit) completes without OOM kill |
| `TC-04` | Post-load health & RSS check | Container remains alive and `/health` still returns HTTP 200 |
