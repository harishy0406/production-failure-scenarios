#!/usr/bin/env python3
"""
Mock webhook receiver simulating a notification endpoint (e.g. Slack / PagerDuty / OpsGenie).
Logs incoming Alertmanager notifications to file and standard output.
"""

import http.server
import json
import os

LOG_FILE = "/app/received_alerts.log"
PORT = 5001


class WebhookHandler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == "/health":
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.end_headers()
            self.wfile.write(b'{"status":"healthy"}')
            return

        if self.path == "/alerts":
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.end_headers()
            alerts = []
            if os.path.exists(LOG_FILE):
                with open(LOG_FILE, "r") as f:
                    for line in f:
                        if line.strip():
                            try:
                                alerts.append(json.loads(line))
                            except Exception:
                                pass
            self.wfile.write(json.dumps(alerts).encode("utf-8"))
            return

        self.send_response(404)
        self.end_headers()

    def do_POST(self):
        if self.path == "/webhook":
            content_length = int(self.headers.get("Content-Length", 0))
            post_data = self.rfile.read(content_length)

            try:
                payload = json.loads(post_data.decode("utf-8"))
                alert_names = [a.get("labels", {}).get("alertname", "unknown") for a in payload.get("alerts", [])]
                print(f"[RECEIVER] Received notification for alerts: {', '.join(alert_names)}", flush=True)

                with open(LOG_FILE, "a") as f:
                    f.write(json.dumps(payload) + "\n")

                self.send_response(200)
                self.send_header("Content-Type", "application/json")
                self.end_headers()
                self.wfile.write(b'{"status":"success"}')
            except Exception as e:
                print(f"[ERROR] Invalid payload: {e}", flush=True)
                self.send_response(400)
                self.end_headers()
            return

        self.send_response(404)
        self.end_headers()

    def log_message(self, format, *args):
        pass


def main():
    print(f"[RECEIVER] Starting mock alert receiver on port {PORT}...", flush=True)
    server_address = ("", PORT)
    httpd = http.server.HTTPServer(server_address, WebhookHandler)
    try:
        httpd.serve_forever()
    except KeyboardInterrupt:
        httpd.server_close()


if __name__ == "__main__":
    main()
