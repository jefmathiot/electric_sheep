"""Records every HTTP request (method, path, body); GET /requests returns
them as JSON, DELETE /requests clears them. Test-only."""
import json
from http.server import BaseHTTPRequestHandler, HTTPServer

LOG = []


class Handler(BaseHTTPRequestHandler):
    def _reply(self, payload, code=200):
        body = json.dumps(payload).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def _record(self):
        length = int(self.headers.get("Content-Length") or 0)
        body = self.rfile.read(length).decode() if length else ""
        LOG.append({"method": self.command, "path": self.path, "body": body})
        self._reply({"ok": True})

    def do_GET(self):
        if self.path == "/requests":
            self._reply(LOG)
        else:
            self._record()

    def do_DELETE(self):
        if self.path == "/requests":
            LOG.clear()
            self._reply({"ok": True})
        else:
            self._record()

    do_POST = do_PUT = _record

    def log_message(self, *args):
        pass


HTTPServer(("0.0.0.0", 8099), Handler).serve_forever()
