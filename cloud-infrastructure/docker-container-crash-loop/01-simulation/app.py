#!/usr/bin/env python3
"""
Simulated background worker service.
Records PID on boot and removes it on graceful shutdown.
"""

import os
import signal
import sys
import time

PID_FILE = "/app/run/worker.pid"
HEALTH_FILE = "/app/run/worker.health"


def cleanup(*args):
    print("[INFO] Clean shutdown signal received. Removing lockfile...", flush=True)
    if os.path.exists(PID_FILE):
        try:
            os.remove(PID_FILE)
        except OSError:
            pass
    if os.path.exists(HEALTH_FILE):
        try:
            os.remove(HEALTH_FILE)
        except OSError:
            pass
    sys.exit(0)


def main():
    signal.signal(signal.SIGTERM, cleanup)
    signal.signal(signal.SIGINT, cleanup)

    os.makedirs(os.path.dirname(PID_FILE), exist_ok=True)
    pid = os.getpid()

    # Record active process ID
    with open(PID_FILE, "w") as f:
        f.write(str(pid))

    print(f"[WORKER] Worker started successfully (PID: {pid}). Processing jobs...", flush=True)

    job_counter = 1
    while True:
        with open(HEALTH_FILE, "w") as f:
            f.write(f"healthy:{time.time()}")
        print(f"[WORKER] Processed background queue task #{job_counter}", flush=True)
        job_counter += 1
        time.sleep(2)


if __name__ == "__main__":
    main()
