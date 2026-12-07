#!/usr/bin/env python3
"""
Mock upstream payment service with dynamically configurable response delay.
"""

import http.server
import json
import os
import threading
import time

PORT = 9000
DELAY_LOCK = threading.Lock()
DELAY_SEC = float(os.environ.get("INITIAL_DELAY_SEC", "0.05"))


class UpstreamHandler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == "/health":
            with DELAY_LOCK:
                delay = DELAY_SEC
            self._send_json(200, {"status": "healthy", "delay_sec": delay})
            return
        self.send_response(404)
        self.end_headers()

    def do_POST(self):
        global DELAY_SEC
        length = int(self.headers.get("Content-Length", "0"))
        raw = self.rfile.read(length) if length > 0 else b"{}"
        try:
            body = json.loads(raw.decode("utf-8"))
        except Exception:
            body = {}

        if self.path == "/admin/delay":
            new_delay = float(body.get("delay_sec", 0.05))
            with DELAY_LOCK:
                DELAY_SEC = new_delay
            print(f"[UPSTREAM] Updated simulated delay to {new_delay}s", flush=True)
            self._send_json(200, {"delay_sec": new_delay})
            return

        if self.path == "/charge":
            with DELAY_LOCK:
                delay = DELAY_SEC
            time.sleep(delay)
            self._send_json(200, {"status": "charged", "delay_sec": delay})
            return

        self.send_response(404)
        self.end_headers()

    def _send_json(self, code: int, payload: dict):
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.end_headers()
        self.wfile.write(json.dumps(payload).encode("utf-8"))

    def log_message(self, format, *args):
        pass


def main():
    print(f"[UPSTREAM] Payment API listening on :{PORT} (delay={DELAY_SEC}s)", flush=True)
    server = http.server.ThreadingHTTPServer(("", PORT), UpstreamHandler)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        server.server_close()


if __name__ == "__main__":
    main()
