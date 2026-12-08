import json
import os
import socket
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

BODY = json.dumps({"entregas": [{"id": n, "estado": "en camino"} for n in range(30)]}).encode()


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path.split("?")[0] not in ("/", "/health"):
            self.send_error(404)
            return
        health = self.path == "/health"
        if not health:
            time.sleep(int(os.getenv("DELAY_MS", "500")) / 1000)
        body = b'{"ok":true}' if health else BODY
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("X-Backend", socket.gethostname())
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


class Server(ThreadingHTTPServer):
    request_queue_size = 256


if __name__ == "__main__":
    Server(("0.0.0.0", 8000), Handler).serve_forever()
