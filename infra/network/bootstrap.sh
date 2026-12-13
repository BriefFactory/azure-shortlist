#!/bin/bash
set -eu
cat >/opt/check.py <<'PY'
from http.server import BaseHTTPRequestHandler,ThreadingHTTPServer
import socket,urllib.request
class Check(BaseHTTPRequestHandler):
    def do_GET(self):
        status=200
        try:
            if self.path=='/health':
                body=b'ok'
            elif '${tier}'=='web':
                body=urllib.request.urlopen('http://10.46.2.10:8080/',timeout=5).read()
            else:
                ip=socket.gethostbyname('${sql}')
                if not ip.startswith('10.46.3.'):
                    raise ValueError('unexpected DNS answer')
                with socket.create_connection((ip,1433),3):
                    body=b'Private SQL network check passed'
        except Exception as exc:
            print(type(exc).__name__,str(exc),flush=True)
            status,body=503,b'Dependency unavailable'
        self.send_response(status)
        self.end_headers()
        self.wfile.write(body)
ThreadingHTTPServer(('0.0.0.0',8080),Check).serve_forever()
PY
cat >/etc/systemd/system/check.service <<'UNIT'
[Unit]
After=network-online.target
[Service]
User=nobody
ExecStart=/usr/bin/python3 /opt/check.py
Restart=always
NoNewPrivileges=yes
[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
systemctl enable --now check
