# Preventive Measures: Alertmanager Route Failures

## 1. Mandatory Fallback Receiver (Catch-All)
Never configure a dead-end or empty receiver as the root route. The root route of `alertmanager.yml` must always point to a reliable default notification receiver (e.g. general SRE on-call channel):

```yaml
route:
  group_by: ['alertname', 'cluster']
  group_wait: 10s
  group_interval: 1m
  repeat_interval: 4h
  # All unmatched alerts must route here
  receiver: 'default-oncall'

receivers:
  - name: 'default-oncall'
    webhook_configs:
      - url: 'https://pagerduty.example.com/webhook'
```

## 2. Dead Man's Snitch / Watchdog Pattern
Deploy an `AlwaysFiring` Watchdog alert rule in Prometheus. The alert constantly fires into Alertmanager, which forwards it to an external heartbeat monitoring service (such as Dead Man's Snitch, Healthchecks.io, or Cronitor).

If Alertmanager stops dispatching notifications or a route black hole occurs, the external service stops receiving the heartbeat and pages the on-call team through an independent channel.

## 3. Configuration Testing with amtool in CI
Before deploying any configuration change to Alertmanager, validate syntax and routing trees using `amtool`:

```bash
# Validate syntax
amtool check-config /etc/alertmanager/alertmanager.yml

# Test routing for critical alerts
amtool config routes test --config.file=/etc/alertmanager/alertmanager.yml alertname=DatabaseCrash severity=critical
```
