"""Serve the built app and its existing public API on the same local origin."""
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.error import HTTPError, URLError
from urllib.parse import parse_qs, urlencode, urlsplit
from urllib.request import urlopen
import argparse
import json


WEB_ROOT = Path(__file__).resolve().parents[1] / 'build' / 'web'
API = 'https://subway-black.vercel.app'


class Handler(SimpleHTTPRequestHandler):
    def do_GET(self):
        parts = urlsplit(self.path)
        if not parts.path.startswith('/api/'):
            return super().do_GET()
        # Fixed public upstream and allowlisted endpoints, never an open proxy.
        parameter = {'/api/position': 'line', '/api/arrival': 'station'}.get(parts.path)
        query = parse_qs(parts.query)
        if parameter is None or parameter not in query:
            self.send_error(400, 'Unknown API request')
            return
        upstream = API + parts.path + '?' + urlencode({parameter: query[parameter][0]})
        try:
            with urlopen(upstream, timeout=10) as response:
                body = response.read()
                status = response.status
        except HTTPError as error:
            body = error.read()
            status = error.code
        except (URLError, TimeoutError, OSError):
            body = json.dumps({'error': 'Train information is temporarily unavailable.'}).encode()
            status = 502
        self.send_response(status)
        self.send_header('Content-Type', 'application/json; charset=utf-8')
        self.send_header('Access-Control-Allow-Origin', '*')
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--port', type=int, default=8420)
    args = parser.parse_args()
    server = ThreadingHTTPServer(('127.0.0.1', args.port), partial(Handler, directory=str(WEB_ROOT)))
    print(f'Dochak preview: http://127.0.0.1:{args.port}', flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        server.server_close()
