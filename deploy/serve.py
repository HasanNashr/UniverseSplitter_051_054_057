#!/usr/bin/env python3
"""Serve a versioned Vector Valley Web release locally for verification.

Default: deploy/v0.14.0 on http://127.0.0.1:3209/.

Mirrors the production header contract from docs/phase14-deployment.md:
  - .wasm -> application/wasm, .pck -> application/octet-stream
  - index.html and index.js: no-cache (must revalidate every load)
  - .wasm/.pck/.png inside a versioned directory: immutable, one year
  - gzip (or a precompressed .br sidecar) negotiated via Accept-Encoding,
    always with Vary: Accept-Encoding
  - checksums.sha256 (when present) is verified before serving.

Usage:
    python3 deploy/serve.py
    python3 deploy/serve.py --dir deploy/v0.14.0 --port 3209
"""
from __future__ import annotations

import argparse
import gzip
import hashlib
import os
import sys
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

EXTRA_TYPES = {
    ".wasm": "application/wasm",
    ".pck": "application/octet-stream",
    ".worklet.js": "text/javascript",
}
COMPRESSIBLE = {".wasm", ".pck", ".js", ".html", ".json", ".css", ".txt", ".svg"}
IMMUTABLE = {".wasm", ".pck", ".png"}


def verify_checksums(root: Path) -> int:
    """Verify checksums.sha256 in root; returns number of files checked."""
    manifest = root / "checksums.sha256"
    if not manifest.is_file():
        print(f"[serve] no checksum manifest in {root}; skipping integrity check")
        return 0
    checked = 0
    for line in manifest.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line:
            continue
        expected, name = line.split(None, 1)
        name = name.lstrip("*")
        target = root / name
        if not target.is_file():
            raise SystemExit(f"[serve] checksum FAIL: missing {name}")
        digest = hashlib.sha256(target.read_bytes()).hexdigest()
        if digest != expected:
            raise SystemExit(f"[serve] checksum FAIL: {name}")
        checked += 1
    print(f"[serve] checksums OK ({checked} files)")
    return checked


class ReleaseHandler(SimpleHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    _cache: dict[tuple[str, str], bytes] = {}

    def log_message(self, format: str, *args) -> None:  # noqa: A002 - stdlib signature
        sys.stderr.write("%s - %s\n" % (self.address_string(), format % args))

    def guess_type(self, path) -> str:
        path = os.fspath(path)
        if path.endswith(".worklet.js"):
            return "text/javascript"
        ext = os.path.splitext(path)[1].lower()
        if ext in EXTRA_TYPES:
            return EXTRA_TYPES[ext]
        if ext == ".html":
            return "text/html; charset=utf-8"
        return super().guess_type(path)

    def cache_control(self, path: str) -> str:
        ext = os.path.splitext(path)[1].lower()
        if ext in IMMUTABLE:
            return "public, max-age=31536000, immutable"
        return "no-cache"

    def _negotiate(self) -> str:
        accept = (self.headers.get("Accept-Encoding") or "").lower()
        if "br" in accept:
            return "br"
        if "gzip" in accept:
            return "gzip"
        return ""

    def _body(self, fs_path: str, encoding: str) -> bytes:
        with open(fs_path, "rb") as fh:
            raw = fh.read()
        if not encoding:
            return raw
        sidecar = fs_path + "." + encoding
        if os.path.isfile(sidecar):
            with open(sidecar, "rb") as fh:
                return fh.read()
        if encoding == "br":
            return raw  # no brotli encoder here: never claim br without a body
        key = (fs_path, encoding)
        cached = self._cache.get(key)
        if cached is None:
            cached = gzip.compress(raw, compresslevel=6)
            self._cache[key] = cached
        return cached

    def _serve(self, with_body: bool) -> None:
        fs_path = self.translate_path(self.path)
        if os.path.isdir(fs_path):
            if with_body:
                super().do_GET()
            else:
                super().do_HEAD()
            return
        if not os.path.isfile(fs_path):
            self.send_error(404, "File not found")
            return
        ext = os.path.splitext(fs_path)[1].lower()
        encoding = self._negotiate() if ext in COMPRESSIBLE else ""
        if encoding == "br" and not os.path.isfile(fs_path + ".br"):
            encoding = "gzip" if "gzip" in (self.headers.get("Accept-Encoding") or "").lower() else ""
        body = self._body(fs_path, encoding)
        self.send_response(200)
        self.send_header("Content-Type", self.guess_type(fs_path))
        self.send_header("Content-Length", str(len(body)))
        if encoding:
            self.send_header("Content-Encoding", encoding)
            self.send_header("Vary", "Accept-Encoding")
        self.send_header("Cache-Control", self.cache_control(fs_path))
        self.send_header("X-Content-Type-Options", "nosniff")
        self.end_headers()
        if with_body:
            self.wfile.write(body)

    def do_GET(self) -> None:  # noqa: N802 - stdlib naming
        self._serve(with_body=True)

    def do_HEAD(self) -> None:  # noqa: N802 - stdlib naming
        self._serve(with_body=False)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dir", default="deploy/v0.14.0", help="release directory to serve")
    parser.add_argument("--port", type=int, default=3209)
    parser.add_argument("--bind", default="127.0.0.1")
    parser.add_argument("--skip-verify", action="store_true", help="skip checksums.sha256 verification")
    args = parser.parse_args()
    root = Path(args.dir).resolve()
    if not root.is_dir():
        parser.error(f"directory not found: {root}")
    if not args.skip_verify:
        verify_checksums(root)
    handler = lambda *a, **kw: ReleaseHandler(*a, directory=str(root), **kw)  # noqa: E731
    server = ThreadingHTTPServer((args.bind, args.port), handler)
    print(f"serving {root} on http://{args.bind}:{args.port}")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
