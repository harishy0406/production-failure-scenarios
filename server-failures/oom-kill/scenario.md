# Incident Narrative: Out Of Memory (OOM) Kill

## Context

An internal image-metadata API runs inside a Docker container with a strict 64MB memory limit (`mem_limit: 64m` and swap disabled). Under normal traffic, the Python worker stays around 18MB RSS. A recent deployment added an in-memory request cache (`MAX_CACHE_ITEMS=0`, meaning unbounded) to speed up repeated payload lookups.

## Incident Timeline

- **09:10 UTC**: A batch client begins sending large payloads to `/ingest` with unique keys.
- **09:12 UTC**: Container RSS climbs past 48MB, then hits the 64MB cgroup ceiling.
- **09:13 UTC**: The Linux kernel page allocator fails to reclaim pages inside the container cgroup and invokes `oom_kill_process()`.
- **09:13 UTC**: The kernel sends `SIGKILL` (`kill -9`) to PID 1 (`python3 app.py`). The container exits immediately with status `137` and `OOMKilled: true`.
- **09:14 UTC**: Upstream load balancers drop the backend with `502 Bad Gateway`. No Python exception or stack trace appears in application stdout.

## Observed Symptoms

1. Container terminates abruptly with exit code `137` (`128 + 9`).
2. `docker inspect` reports `"OOMKilled": true`.
3. Application logs stop mid-request with zero traceback or shutdown message.
4. Kernel ring buffer (`dmesg -T`) records `Memory cgroup out of memory: Killed process ... (python3)`.

## Recovery Goal

Confirm the termination was a kernel OOM kill rather than an application bug, enable bounded LRU eviction (`MAX_CACHE_ITEMS=50`) or right-size the memory limit, restart the service, and verify steady-state memory under load.
