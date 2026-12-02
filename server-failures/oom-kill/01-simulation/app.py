#!/usr/bin/env python3
"""
Lightweight HTTP worker that simulates an in-memory cache leak when MAX_CACHE_ITEMS=0.
"""

from collections import OrderedDict
import http.server
import json
import os

PORT = 8080
MAX_CACHE_ITEMS = int(os.environ.get("MAX_CACHE_ITEMS", "0"))
CACHE: OrderedDict[str, bytes] = OrderedDict()
SEQ = 0


class WorkerHandler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == "/health":
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.end_headers()
            body = {
                "status": "healthy",
                "cached_items": len(CACHE),
                "max_cache_items": MAX_CACHE_ITEMS,
            }
            self.wfile.write(json.dumps(body).encode("utf-8"))
            return

        self.send_response(404)
        self.end_headers()

    def do_POST(self):
        global SEQ
        if self.path.startswith("/ingest"):
            length = int(self.headers.get("Content-Length", "0"))
            raw = self.rfile.read(length) if length > 0 else b"{}"
            try:
                data = json.loads(raw.decode("utf-8"))
            except Exception:
                data = {}

            mb = int(data.get("mb", 4))
            SEQ += 1
            key = f"item-{SEQ}"
            # Allocate a real anonymous bytearray so RSS grows immediately
            CACHE[key] = b"x" * (mb * 1024 * 1024)

            if MAX_CACHE_ITEMS > 0:
                while len(CACHE) > MAX_CACHE_ITEMS:
                    CACHE.popitem(last=False)

            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.end_headers()
            resp = {"stored": key, "cached_items": len(CACHE), "allocated_mb": mb}
            self.wfile.write(json.dumps(resp).encode("utf-8"))
            return

        self.send_response(404)
        self.end_headers()

    def log_message(self, format, *args):
        pass


def main():
    print(f"[WORKER] Listening on :{PORT} (MAX_CACHE_ITEMS={MAX_CACHE_ITEMS})", flush=True)
    httpd = http.server.HTTPServer(("", PORT), WorkerHandler)
    try:
        httpd.serve_forever()
    except KeyboardInterrupt:
        httpd.server_close()


if __name__ == "__main__":
    main()
