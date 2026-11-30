# Detailed Scenario Narrative: Alertmanager Route Black Hole

## Context
At 11:00 UTC, a database connection pool exhausted, causing multiple backend APIs to degrade. Inside Prometheus, the alert `CriticalDatabaseConnectionPoolExhausted` entered the `FIRING` state.

However, no pages were delivered to PagerDuty or Slack. The on-call team only discovered the outage 45 minutes later when customers began opening tickets.

When engineers inspected Prometheus:
- Alert state: `FIRING`
- Alert was being actively forwarded to Alertmanager at `http://alertmanager:9093`.

When inspecting Alertmanager:
- Alerts were received via `/api/v2/alerts`.
- Notification counter: 0 notifications dispatched.

## The "Black Hole" Route Pattern
Alertmanager processes alerts using a tree-based routing structure:
```yaml
route:
  receiver: 'default-blackhole'
  group_by: ['alertname', 'cluster']
  routes:
    - matchers:
        - severity = critical
        - team = core-infra
      receiver: 'pagerduty-urgent'
```

If an alert has labels `severity: critical` but `team: database`, it does not match the child route. It falls back to the top-level route. If the top-level receiver points to an unconfigured webhook, an invalid channel, or a dummy receiver (`default-blackhole`), the alert vanishes without generating an external notification.

## Investigation Path
1. Check if Prometheus is successfully sending alerts to Alertmanager:
   ```bash
   curl -s http://localhost:9090/api/v1/alerts | jq .
   ```
2. Inspect Alertmanager's active alerts and receiver status:
   ```bash
   curl -s http://localhost:9093/api/v2/alerts | jq .
   ```
3. Check Alertmanager notification failure metrics:
   ```bash
   curl -s http://localhost:9093/metrics | grep -E "alertmanager_notifications_(failed|total)"
   ```
4. Review the routing tree in `alertmanager.yml`.

## Resolution
Correct the routing configuration to ensure that all unmatched alerts fall back to an active default receiver, and reload the service via its management API:
```bash
curl -X POST http://localhost:9093/-/reload
```
Alertmanager immediately evaluates pending alerts against the updated routing tree and dispatches notifications.
