# Manual Recovery Runbook: Out Of Memory (OOM) Kill

## Prerequisites

- Docker CLI and Docker Compose access on the host.
- Access to application configuration or environment variables.

---

## Step 1: Confirm Kernel OOM Termination

Inspect the terminated container's exit state and `OOMKilled` flag:

```bash
docker inspect scenario-oom-worker --format 'Status={{.State.Status}} ExitCode={{.State.ExitCode}} OOMKilled={{.State.OOMKilled}}'
```

On a Linux host, check the kernel ring buffer for the cgroup kill record:

```bash
dmesg -T | grep -iE 'oom|killed process' | tail -n 10
```

Look for `ExitCode=137` and `OOMKilled=true`.

## Step 2: Do Not Simply Restart Without Fixing the Memory Leak

Restarting with `MAX_CACHE_ITEMS=0` will repeat the OOM kill as soon as traffic resumes. Check `01-simulation/docker-compose.yml` or environment overrides to ensure `MAX_CACHE_ITEMS` is bounded.

With a 64MB container limit and ~18MB Python baseline RSS, capping cache entries at `MAX_CACHE_ITEMS=3` (for 8MB test payloads, ~24MB cache + ~18MB base = ~42MB RSS) keeps usage safely below 64MB.

## Step 3: Redeploy With Bounded Memory Cache

Restart the service with `MAX_CACHE_ITEMS=3`:

```bash
cd ../../01-simulation
MAX_CACHE_ITEMS=3 docker compose up -d
```

## Step 4: Verify Health and Memory Stability

Confirm `/health` reports the bounded limit:

```bash
curl -s http://localhost:8085/health
```

Watch live container memory usage while sending traffic:

```bash
docker stats --no-stream scenario-oom-worker
```
