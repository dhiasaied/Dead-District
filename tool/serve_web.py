"""Serves build/web on http://localhost:5316 (python tool/serve_web.py [port])."""
import functools
import http.server
import pathlib
import sys


class Server(http.server.ThreadingHTTPServer):
    request_queue_size = 256  # the game loads many files at once


class Handler(http.server.SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header('Cache-Control', 'no-cache')
        super().end_headers()

    def log_message(self, *args):
        pass


root = pathlib.Path(__file__).resolve().parent.parent / 'build' / 'web'
port = int(sys.argv[1]) if len(sys.argv) > 1 else 5316
print(f'DEAD DISTRICT on http://localhost:{port}', flush=True)
Server(('127.0.0.1', port), functools.partial(Handler, directory=str(root))).serve_forever()
