# Root Cause Analysis: Linux Cgroup OOM Kill

## 1. Failure Mechanism

Linux enforces container memory boundaries using cgroups (`memory.max` in cgroups v2, `memory.limit_in_bytes` in cgroups v1). When a process allocates anonymous heap pages that push the cgroup usage to its hard limit and no swap or reclaimable page cache is available:

1. The kernel enters direct memory reclaim inside the cgroup.
2. If reclaim cannot free enough pages, the kernel invokes the cgroup OOM killer.
3. The OOM killer calculates `oom_score` for processes in that cgroup and sends `SIGKILL` (signal `9`) to the top consumer.
4. Because `SIGKILL` cannot be caught or ignored by user space, the process exits immediately with code `137` (`128 + 9`), leaving no application-level crash dump or Python traceback.

## 2. Why This Outage Happened

Two conditions combined to trigger the crash:
- **Unbounded In-Memory Cache**: `app.py` stored incoming payloads in a global dictionary when `MAX_CACHE_ITEMS=0` (unbounded mode). Every unique request permanently pinned heap memory.
- **Hard Cgroup Ceiling Without Swap**: The container ran with `mem_limit: 64m` and `memswap_limit: 64m` (zero swap headroom), so RSS growth hit the hard wall almost immediately.

## 3. Forensic Evidence

Inspecting Docker container state after termination:

```bash
$ docker inspect scenario-oom-worker --format '{{.State.ExitCode}} OOMKilled={{.State.OOMKilled}}'
137 OOMKilled=true
```

Kernel log (`dmesg` / `journalctl -k`) on a Linux host shows:

```text
[Tue Dec 02 09:13:04 2026] Memory cgroup out of memory: Killed process 18421 (python3) total-vm:89240kB, anon-rss:64912kB, file-rss:1024kB, shmem-rss:0kB
```

Notice the signature:
- `ExitCode = 137` (`128 + SIGKILL`).
- `OOMKilled = true`.
- `anon-rss` matches the 64MB cgroup limit.

## 4. Why Simple Restarts Fail

If `restart: always` or Kubernetes restarts the pod without fixing the unbounded cache or raising the memory limit, the service enters a `CrashLoopBackOff` / restart loop every time batch traffic arrives.

## 5. Safe Remediation Path

1. **Verify OOM telemetry** via `docker inspect` (`State.OOMKilled`) and exit code `137`.
2. **Bound application memory** by enforcing a finite `MAX_CACHE_ITEMS` cap (FIFO/LRU eviction) and setting `PYTHONMALLOC` / worker concurrency limits.
3. **Redeploy / restart** the container with the bounded configuration.
4. **Stress-test `/ingest`** while watching `docker stats --no-stream` to confirm RSS plateaus below the 64MB ceiling.
