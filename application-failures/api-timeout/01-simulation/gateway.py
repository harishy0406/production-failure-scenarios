#!/usr/bin/env python3
"""
Checkout gateway with a bounded worker pool, configurable upstream timeout,
and optional fail-fast circuit breaker.
"""

import http.server
import json
import os
import socket
import threading
import time
import urllib.error
import urllib.request

PORT = 8080
MAX_WORKERS = 4
WORKER_SEMAPHORE = threading.Semaphore(MAX_WORKERS)
STATE_LOCK = threading.Lock()
ACTIVE_WORKERS = 0

UPSTREAM_URL = os.environ.get("UPSTREAM_URL", "http://upstream:9000/charge")
RAW_TIMEOUT = float(os.environ.get("UPSTREAM_TIMEOUT_SEC", "0"))
UPSTREAM_TIMEOUT = RAW_TIMEOUT if RAW_TIMEOUT > 0 else None
CB_ENABLED = os.environ.get("CIRCUIT_BREAKER_ENABLED", "false").lower() == "true"

CONSECUTIVE_FAILURES = 0
CIRCUIT_OPEN_UNTIL = 0.0
CB_THRESHOLD = 3
CB_COOLDOWN_SEC = 10.0


def current_circuit_state() -> str:
    if not CB_ENABLED:
        return "disabled"
    if time.time() < CIRCUIT_OPEN_UNTIL:
        return "open"
    return "closed"


class GatewayHandler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == "/health":
            self._send_json(200, {"status": "healthy", "circuit_state": current_circuit_state()})
            return

        if self.path == "/status":
            with STATE_LOCK:
                active = ACTIVE_WORKERS
            self._send_json(200, {
                "active_workers": active,
                "max_workers": MAX_WORKERS,
                "upstream_timeout_sec": RAW_TIMEOUT,
                "circuit_state": current_circuit_state(),
            })
            return

        self.send_response(404)
        self.end_headers()

    def do_POST(self):
        global ACTIVE_WORKERS, CONSECUTIVE_FAILURES, CIRCUIT_OPEN_UNTIL

        if self.path != "/checkout":
            self.send_response(404)
            self.end_headers()
            return

        if CB_ENABLED and time.time() < CIRCUIT_OPEN_UNTIL:
            self._send_json(503, {"error": "Circuit breaker OPEN (fast-fail)"})
            return

        acquired = WORKER_SEMAPHORE.acquire(blocking=False)
        if not acquired:
            print(f"[GATEWAY] Rejecting /checkout: 503 Worker Pool Exhausted ({MAX_WORKERS}/{MAX_WORKERS} busy)", flush=True)
            self._send_json(503, {"error": "Worker pool exhausted"})
            return

        with STATE_LOCK:
            ACTIVE_WORKERS += 1

        try:
            req = urllib.request.Request(UPSTREAM_URL, data=b"{}", method="POST")
            with urllib.request.urlopen(req, timeout=UPSTREAM_TIMEOUT) as resp:
                body = json.loads(resp.read().decode("utf-8"))
            with STATE_LOCK:
                CONSECUTIVE_FAILURES = 0
            self._send_json(200, {"status": "ok", "upstream": body})
        except (urllib.error.URLError, socket.timeout, TimeoutError) as exc:
            with STATE_LOCK:
                CONSECUTIVE_FAILURES += 1
                if CB_ENABLED and CONSECUTIVE_FAILURES >= CB_THRESHOLD:
                    CIRCUIT_OPEN_UNTIL = time.time() + CB_COOLDOWN_SEC
                    print("[GATEWAY] Circuit breaker tripped to OPEN!", flush=True)
            self._send_json(504, {"error": f"Upstream timeout or error: {exc}"})
        finally:
            with STATE_LOCK:
                ACTIVE_WORKERS -= 1
            WORKER_SEMAPHORE.release()

    def _send_json(self, code: int, payload: dict):
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.end_headers()
        self.wfile.write(json.dumps(payload).encode("utf-8"))

    def log_message(self, format, *args):
        pass


def main():
    print(
        f"[GATEWAY] Listening on :{PORT} (timeout={UPSTREAM_TIMEOUT}, circuit_breaker={CB_ENABLED})",
        flush=True,
    )
    server = http.server.ThreadingHTTPServer(("", PORT), GatewayHandler)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        server.server_close()


if __name__ == "__main__":
    main()
