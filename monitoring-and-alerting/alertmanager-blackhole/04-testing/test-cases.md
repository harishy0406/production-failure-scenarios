# Test Cases: Alertmanager Notification Pipeline

## Acceptance Criteria
Following routing tree recovery, the alerting stack must pass all checks before resolving the incident:

| Test ID | Objective | Procedure | Expected Result |
|---|---|---|---|
| TC-01 | Alertmanager Health | `curl http://localhost:9093/-/ready` | Returns HTTP 200 OK |
| TC-02 | Webhook Receiver Health | `curl http://localhost:5001/health` | Returns HTTP 200 with status "healthy" |
| TC-03 | Generic Alert Delivery | Send alert lacking specialized tier labels | Webhook receiver logs incoming notification |
| TC-04 | Critical Alert Delivery | Send critical database alert | Webhook receiver records notification within 5 seconds |
| TC-05 | No Delivery Failures | Inspect Alertmanager `/metrics` | `alertmanager_notifications_failed_total` does not increment |
