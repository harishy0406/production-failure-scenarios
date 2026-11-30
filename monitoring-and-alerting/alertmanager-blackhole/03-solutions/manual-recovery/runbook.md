# Manual Recovery Runbook: Alertmanager Route Black Hole

**Target Service:** Prometheus Alertmanager (`scenario-alertmanager`)  
**Target Configuration:** `01-simulation/alertmanager.yml`  
**Required Tools:** `curl`, `jq`, text editor

---

## Step 1: Diagnose Root Route Configuration
Query Alertmanager status to inspect active routing:
```bash
curl -s http://localhost:9093/api/v2/status | jq '.config.original' -r
```
Look for:
```yaml
route:
  receiver: 'blackhole'
```
Any alert that does not strictly match child routes is being discarded by this receiver.

---

## Step 2: Restore Catch-All Default Receiver
Open `01-simulation/alertmanager.yml` and point the top-level receiver to an active notification channel:

```yaml
global:
  resolve_timeout: 1m

route:
  group_by: ['alertname', 'cluster', 'service']
  group_wait: 2s
  group_interval: 2s
  repeat_interval: 10m
  # Restore active catch-all receiver
  receiver: 'oncall-webhook'

receivers:
  - name: 'oncall-webhook'
    webhook_configs:
      - url: 'http://mock_receiver:5001/webhook'
        send_resolved: true
```

---

## Step 3: Trigger Zero-Downtime Hot Reload
Issue a configuration reload signal without restarting the container:
```bash
curl -X POST http://localhost:9093/-/reload
```

Verify reload in Alertmanager container logs:
```bash
docker logs --tail 10 scenario-alertmanager | grep -i "loading configuration"
```

---

## Step 4: Verify Notification Pipeline
Send a test canary alert without specialized tags:
```bash
curl -s -X POST http://localhost:9093/api/v2/alerts \
  -H "Content-Type: application/json" \
  -d '[{
    "labels": {
      "alertname": "RecoveryVerificationAlert",
      "severity": "critical"
    },
    "annotations": {
      "summary": "Verifying notification delivery post-recovery"
    }
  }]'
```

Check the receiver to confirm delivery:
```bash
curl -s http://localhost:5001/alerts | grep "RecoveryVerificationAlert"
```

Proceed to run `./04-testing/validation.sh` to complete acceptance verification.
