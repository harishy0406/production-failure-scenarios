# Preventive Measures: Avoiding Cgroup OOM Kills

## 1. Never Ship Unbounded In-Memory Caches

Every in-process cache (`dict`, `OrderedDict`, `functools.lru_cache`) must have an explicit `maxsize` or byte budget. Never use `0` or `None` as a production default for cache capacity.

## 2. Set Explicit Memory Requests, Limits, and Soft Thresholds

- In Kubernetes/Docker, pair `memory.limit` with `GOMEMLIMIT` (Go), `-Xmx` (JVM), or worker RSS recycling (`--max-requests` in Gunicorn/Celery) so the runtime triggers GC or graceful worker recycling before hitting the kernel cgroup ceiling.
- Keep at least 20-30% headroom above steady-state P99 RSS to absorb GC spikes and concurrent request buffers.

## 3. Configure `oom_score_adj` for Critical Daemons

Protect host-level daemons (`sshd`, `systemd-journald`, `kubelet`, `dockerd`) from host-wide OOM kills by setting negative `OOMScoreAdjust` values in their systemd unit files:

```ini
[Service]
OOMScoreAdjust=-900
```

## 4. Alert Before Reaching 100% Cgroup Limit

Kernel OOM kills happen instantaneously at 100% `memory.max`. Deploy Prometheus cAdvisor/node alerts (see `memory-alert-rules.yml`) to warn at 80% working-set memory and alert on any `oom_kill` cgroup counter increment.
