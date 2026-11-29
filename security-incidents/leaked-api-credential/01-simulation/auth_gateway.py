#!/usr/bin/env python3
"""
Lightweight API gateway with dynamic token authentication and audit logging.
"""

import http.server
import json
import os

TOKENS_FILE = "/app/tokens.json"
PORT = 8080


def load_tokens() -> dict:
    if not os.path.exists(TOKENS_FILE):
        return {}
    try:
        with open(TOKENS_FILE, "r") as f:
            return json.load(f)
    except Exception as e:
        print(f"[ERROR] Failed to load {TOKENS_FILE}: {e}", flush=True)
        return {}


class AuthGatewayHandler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        tokens = load_tokens()

        if self.path == "/health":
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.end_headers()
            active_count = sum(1 for v in tokens.values() if v.get("status") == "active")
            payload = {
                "status": "healthy",
                "active_tokens": active_count
            }
            self.wfile.write(json.dumps(payload).encode("utf-8"))
            return

        if self.path == "/admin/data":
            auth_header = self.headers.get("Authorization", "")
            token = ""
            if auth_header.startswith("Bearer "):
                token = auth_header.split("Bearer ", 1)[1].strip()

            client_ip = self.client_address[0]

            if token and token in tokens and tokens[token].get("status") == "active":
                scope = tokens[token].get("scope", "user")
                print(f"[AUDIT] Token {token} accessed /admin/data (Client: {client_ip}) -> 200 OK", flush=True)
                self.send_response(200)
                self.send_header("Content-Type", "application/json")
                self.end_headers()
                payload = {
                    "status": "authorized",
                    "scope": scope,
                    "data": "Confidential customer records"
                }
                self.wfile.write(json.dumps(payload).encode("utf-8"))
            else:
                masked_token = token[:8] + "..." if len(token) > 8 else (token or "None")
                print(f"[AUDIT] Rejected access with token '{masked_token}' from {client_ip} -> 401 Unauthorized", flush=True)
                self.send_response(401)
                self.send_header("Content-Type", "application/json")
                self.end_headers()
                payload = {
                    "error": "Unauthorized",
                    "message": "Invalid or revoked API token"
                }
                self.wfile.write(json.dumps(payload).encode("utf-8"))
            return

        self.send_response(404)
        self.send_header("Content-Type", "application/json")
        self.end_headers()
        self.wfile.write(json.dumps({"error": "Not Found"}).encode("utf-8"))

    def log_message(self, format, *args):
        # Suppress default noisy access logs, custom audit lines are printed above
        pass


def main():
    print(f"[GATEWAY] Initializing Authentication Gateway on port {PORT}...", flush=True)
    server_address = ("", PORT)
    httpd = http.server.HTTPServer(server_address, AuthGatewayHandler)
    try:
        httpd.serve_forever()
    except KeyboardInterrupt:
        print("[GATEWAY] Shutting down gateway...", flush=True)
        httpd.server_close()


if __name__ == "__main__":
    main()
