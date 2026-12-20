#!/usr/bin/env python3
"""Serve a Godot Web export with correct MIME types and compression.

Usage:
    python tools/serve_web.py --dir build/web-release --port 3200
    python tools/serve_web.py --dir build/web-rust --port 3201 --isolate

Serves .wasm as application/wasm, negotiates Brotli (when the `brotli`
module is available) or gzip, and caches compressed bodies in memory so a
39 MB wasm is compressed once per process, not per request. Static only:
no API backend, no production database.
"""
from __future__ import annotations

import argparse
import gzip
import os
import sys
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer

try:  # optional: brotli gives ~20% smaller transfer than gzip
    import brotli  # type: ignore
except ImportError:  # pragma: no cover - depends on the host
    brotli = None

EXTRA_TYPES = {
    ".wasm": "application/wasm",
    ".pck": "application/octet-stream",
    ".worklet.js": "text/javascript",
}
COMPRESSIBLE = {".wasm", ".pck", ".js", ".html", ".json", ".svg", ".css", ".txt"}


class WebExportHandler(SimpleHTTPRequestHandler):
    """Static handler with compression cache shared by all requests."""

    protocol_version = "HTTP/1.1"
    isolate = False
    _cache: dict[tuple[str, str], bytes] = {}

    def end_headers(self) -> None:
        if self.isolate:
            self.send_header("Cross-Origin-Opener-Policy", "same-origin")
            self.send_header("Cross-Origin-Embedder-Policy", "require-corp")
        super().end_headers()

    def log_message(self, fmt: str, *args) -> None:  # quieter QA logs
        sys.stderr.write("%s - %s\n" % (self.address_string(), fmt % args))

    def guess_type(self, path: str) -> str:
        ext = os.path.splitext(path)[1].lower()
        if path.endswith(".worklet.js"):
            return "text/javascript"
        if ext in EXTRA_TYPES:
            return EXTRA_TYPES[ext]
        return super().guess_type(path)

    def _negotiate(self) -> str:
        accept = (self.headers.get("Accept-Encoding") or "").lower()
        if "br" in accept:  # served from a .br sidecar or the brotli module
            return "br"
        if "gzip" in accept:
            return "gzip"
        return ""

    def _body(self, fs_path: str, encoding: str) -> bytes:
        with open(fs_path, "rb") as fh:
            raw = fh.read()
        if not encoding:
            return raw
        if encoding:
            sidecar = fs_path + ("." + encoding)
            if os.path.isfile(sidecar):  # precompressed artifact wins
                with open(sidecar, "rb") as fh:
                    return fh.read()
            key = (fs_path, encoding)
            cached = self._cache.get(key)
            if cached is None:
                if encoding == "br":
                    if brotli is None:  # no brotli encoder on this host
                        return raw
                    cached = brotli.compress(raw, quality=9)
                else:
                    cached = gzip.compress(raw, compresslevel=6)
                self._cache[key] = cached
            return cached
        return raw

    def _serve(self, with_body: bool) -> None:
        fs_path = self.translate_path(self.path)
        if os.path.isdir(fs_path):
            super().do_GET() if with_body else super().do_HEAD()
            return
        if not os.path.isfile(fs_path):
            self.send_error(404, "File not found")
            return
        ext = os.path.splitext(fs_path)[1].lower()
        encoding = self._negotiate() if ext in COMPRESSIBLE else ""
        if encoding == "br" and brotli is None and not os.path.isfile(fs_path + ".br"):
            encoding = ""  # no brotli body available; never lie in the header
        body = self._body(fs_path, encoding)
        self.send_response(200)
        self.send_header("Content-Type", self.guess_type(fs_path))
        self.send_header("Content-Length", str(len(body)))
        if encoding:
            self.send_header("Content-Encoding", encoding)
            self.send_header("Vary", "Accept-Encoding")
        # QA default: always revalidate so a rebuild is never masked by cache.
        self.send_header("Cache-Control", "no-cache")
        self.end_headers()
        if with_body:
            self.wfile.write(body)

    def do_GET(self) -> None:  # noqa: N802 - stdlib naming
        self._serve(with_body=True)

    def do_HEAD(self) -> None:  # noqa: N802 - stdlib naming
        self._serve(with_body=False)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dir", default="build/web-release", help="export directory")
    parser.add_argument("--port", type=int, default=3200)
    parser.add_argument("--bind", default="127.0.0.1")
    parser.add_argument("--isolate", action="store_true", help="enable cross-origin isolation for Godot Web extensions")
    args = parser.parse_args()
    root = os.path.abspath(args.dir)
    if not os.path.isdir(root):
        parser.error(f"directory not found: {root}")

    class ExportHandler(WebExportHandler):
        isolate = args.isolate

    handler = lambda *a, **kw: ExportHandler(*a, directory=root, **kw)  # noqa: E731
    server = ThreadingHTTPServer((args.bind, args.port), handler)
    scheme = "brotli" if brotli is not None else "gzip"
    print(f"serving {root} on http://{args.bind}:{args.port} (compression: {scheme})")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
