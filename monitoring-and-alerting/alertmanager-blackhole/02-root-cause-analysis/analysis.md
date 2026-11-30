# Root Cause Analysis: Alertmanager Route Black Hole

## 1. Incident Overview
- **Incident Description:** Prometheus alerts fire continuously without delivering notifications to on-call receivers.
- **Root Cause Classification:** Misconfigured routing tree in `alertmanager.yml` where unmatched alerts fall into an unmonitored default receiver.

## 2. Forensic Investigation & Evidence

### Step 1: Verify Alert State in Prometheus
Query the Prometheus alert API:
```bash
curl -s http://localhost:9090/api/v1/alerts | grep -A 5 "CriticalServiceDown"
```

Sample output:
```text
"labels": {
  "alertname": "CriticalServiceDown",
  "severity": "critical",
  "service": "billing-api"
},
"state": "firing",
```
Prometheus proves the alert rule evaluated to true and is actively firing.

### Step 2: Query Alertmanager Active Alerts
Confirm Alertmanager received the alert from Prometheus:
```bash
curl -s http://localhost:9093/api/v2/alerts | grep "CriticalServiceDown"
```
The alert exists inside Alertmanager. The failure occurs in the notification routing stage.

### Step 3: Inspect Alertmanager Configuration and Route Fallback
Inspect the active configuration:
```bash
curl -s http://localhost:9093/api/v2/status | grep -A 20 "route:"
```

Faulty configuration found:
```yaml
route:
  receiver: 'blackhole-receiver'
  routes:
    - matchers:
        - environment = production
        - tier = Tier1
      receiver: 'oncall-team'
```
Because the alert had labels `severity: critical` but lacked `tier: Tier1`, it missed the child route and matched `blackhole-receiver`, dropping the notification silently.

## 3. Contributing Factors
1. Strict AND matchers (`environment = production` AND `tier = Tier1`) excluded alerts lacking the `tier` label.
2. The root route receiver was set to a dead-end receiver instead of a catch-all notification channel.
3. No external dead man's snitch / heartbeat probe was configured to detect alert pipeline outages.
