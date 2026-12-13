import json
import os
import socket
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from threading import Lock

page = Path(__file__).with_name("index.html").read_bytes()
counts = {200: 0, 404: 0, 503: 0}
lock = Lock()


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        path = self.path.split("?")[0]
        status, mime = 200, "application/json"
        if path == "/metrics":
            mime = "text/plain; version=0.0.4"
            with lock:
                body = "".join(
                    f'joblab_requests_total{{code="{k}"}} {v}\n'
                    for k, v in counts.items()
                ).encode()
        elif path in ("/health", "/ready", "/version"):
            if path == "/ready" and os.getenv("FAULT") == "readiness":
                status = 503
            body = json.dumps(
                {
                    "version": os.getenv("RELEASE", "local"),
                    "instance": socket.gethostname(),
                    "ready": status == 200,
                }
            ).encode()
        elif path == "/":
            mime = "text/html; charset=utf-8"
            status = 503 if os.getenv("FAULT") == "homepage" else 200
            body = page if status == 200 else b"Simulated release failure"
        else:
            status, body = 404, b"{}"
        if path not in ("/metrics", "/health", "/ready"):
            with lock:
                counts[status] += 1
        self.send_response(status)
        self.send_header("Content-Type", mime)
        self.send_header("Cache-Control", "no-store")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


if __name__ == "__main__":
    ThreadingHTTPServer(("0.0.0.0", 8080), Handler).serve_forever()
