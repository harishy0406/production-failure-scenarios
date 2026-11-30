---
title: "Alertmanager Route Black Hole (Silent Notification Drop)"
category: "monitoring-and-alerting"
severity: "P1"
technologies: ["Prometheus", "Alertmanager", "Docker", "Python", "Bash"]
difficulty: "Intermediate"
estimated_time: "15m"
status: "Draft"
---

# Scenario: Alertmanager Route Black Hole (Silent Notification Drop)

## 1. Summary
A production outage occurs where services are failing, and alert rules are actively firing in Prometheus, but on-call engineers receive zero notification pages in Slack, PagerDuty, or webhook channels. 

A recent configuration edit to `alertmanager.yml` introduced a routing tree mismatch: an overly restrictive matcher or an invalid default receiver route silently dropped firing alerts into a "black hole" route.

This scenario covers diagnosing silent notification failures, tracing Prometheus-to-Alertmanager pipelines, verifying route evaluation trees, hot-reloading Alertmanager without dropping alerts, and implementing the Watchdog heartbeat pattern.

## 2. Metadata
- **Category:** Monitoring & Observability
- **Severity:** P1 (Silent observability blackout during incidents)
- **Primary Tech:** Prometheus, Alertmanager, Docker, Python, Bash
- **Estimated Time:** 15 minutes
- **Status:** Draft

## 3. Quick Start
Execute the following commands from this scenario directory:

1. **Start the monitoring stack:**
   ```bash
   ./01-simulation/setup.sh
   ```
2. **Inject the broken routing configuration:**
   ```bash
   ./01-simulation/reproduce-failure.sh
   ```
3. **Investigate the notification drop:**
   Follow diagnostic steps in `02-root-cause-analysis/analysis.md` using the Alertmanager API, metrics, and routing checks.
4. **Apply configuration fix and hot reload:**
   Follow manual steps in `03-solutions/manual-recovery/runbook.md` or execute the automated recovery tool:
   ```bash
   python3 03-solutions/automated-recovery/recover_routes.py
   ```
5. **Validate alert delivery:**
   ```bash
   ./04-testing/validation.sh
   ```
6. **Teardown the sandbox:**
   ```bash
   ./01-simulation/teardown.sh
   ```

## 4. Incident Impact
- **Blast Radius:** All on-call alert delivery pipelines (engineers are blind to system failures).
- **RTO:** Under 5 minutes once the routing tree is corrected and reloaded.
- **RPO:** Zero (alerts in Prometheus are buffered in memory until delivery succeeds).

## 5. Recovery Approaches
- **Approach 1 (Manual):** Check Alertmanager metrics (`alertmanager_notifications_failed_total`), inspect `alertmanager.yml`, correct the default fallback receiver, and issue `POST /-/reload`.
- **Approach 2 (Automated):** Run `recover_routes.py` to validate configuration syntax, test route fallbacks, restore verified routes, and trigger hot reload.

## 6. Prevention
- Configure the Watchdog heartbeat alert (Dead Man's Snitch pattern) to verify notification pipeline liveness continuously.
- Validate Alertmanager configuration in CI pipelines before deployment.
