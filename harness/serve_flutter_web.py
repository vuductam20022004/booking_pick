"""Serve a local Flutter build and proxy requests to the workspace backends."""

from argparse import ArgumentParser
from functools import partial
from http.client import HTTPConnection, HTTPException
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit

ROOT = Path(__file__).resolve().parents[1]
WEB = ROOT / "app_dat_san_master" / "build" / "web"
REQUEST_HEADERS = ("Authorization", "Accept", "Content-Type", "Idempotency-Key")
RESPONSE_HEADERS = ("Content-Type", "Cache-Control")


def backend_port(path, ai_port):
    if path.startswith("/api/"):
        return 8080
    if path == "/chat" or path == "/chat/stream" or path.startswith("/voice/"):
        return ai_port
    return None


class PreviewHandler(SimpleHTTPRequestHandler):
    def __init__(self, *args, ai_port, **kwargs):
        self.ai_port = ai_port
        super().__init__(*args, **kwargs)

    def end_headers(self):
        if backend_port(urlsplit(self.path).path, self.ai_port) is None:
            self.send_header("Cache-Control", "no-cache")
        super().end_headers()

    def do_GET(self):
        port = backend_port(urlsplit(self.path).path, self.ai_port)
        if port is None:
            super().do_GET()
        else:
            self._proxy(port)

    def do_POST(self):
        self._api_request()

    def do_PUT(self):
        self._api_request()

    def do_DELETE(self):
        self._api_request()

    def _api_request(self):
        port = backend_port(urlsplit(self.path).path, self.ai_port)
        if port is None:
            self.send_error(404)
        else:
            self._proxy(port)

    def _proxy(self, port):
        headers = {key: self.headers[key] for key in REQUEST_HEADERS if key in self.headers}
        try:
            size = int(self.headers.get("Content-Length", "0"))
        except ValueError:
            self.send_error(400)
            return
        if not 0 <= size <= 8 * 1024 * 1024:
            self.send_error(413)
            return
        body = self.rfile.read(size) if size else None
        parts = urlsplit(self.path)
        target = parts.path + ("?" + parts.query if parts.query else "")
        upstream = HTTPConnection("127.0.0.1", port, timeout=65)
        try:
            upstream.request(self.command, target, body=body, headers=headers)
            result = upstream.getresponse()
            content_type = (result.getheader("Content-Type") or "").lower()
            if content_type.startswith("text/event-stream"):
                self.send_response(result.status)
                self.send_header("Content-Type", "text/event-stream; charset=utf-8")
                self.send_header("Cache-Control", "no-cache, no-store")
                self.send_header("X-Accel-Buffering", "no")
                self.send_header("Connection", "close")
                self.end_headers()
                if upstream.sock is not None:
                    upstream.sock.settimeout(None)
                while True:
                    chunk = result.readline()
                    if not chunk:
                        break
                    self.wfile.write(chunk)
                    self.wfile.flush()
                return

            data = result.read()
            self.send_response(result.status)
            for key in RESPONSE_HEADERS:
                if result.getheader(key) is not None:
                    self.send_header(key, result.getheader(key))
            if result.getheader("Cache-Control") is None:
                self.send_header("Cache-Control", "no-store")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)
        except (BrokenPipeError, ConnectionResetError):
            return
        except (OSError, HTTPException):
            self.send_error(502, "Backend unavailable")
        finally:
            upstream.close()


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("--port", type=int, default=5173)
    parser.add_argument("--ai-port", type=int, default=8000)
    args = parser.parse_args()
    if not (WEB / "index.html").is_file():
        parser.error("Build Flutter Web before starting the preview.")
    handler = partial(PreviewHandler, directory=str(WEB), ai_port=args.ai_port)
    with ThreadingHTTPServer(("127.0.0.1", args.port), handler) as server:
        print(f"Flutter preview at http://127.0.0.1:{args.port}", flush=True)
        server.serve_forever()


if __name__ == "__main__":
    main()
