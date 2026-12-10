#!/usr/bin/env python3
"""Buat sidecar .br/.gz untuk ekspor Web Godot supaya transfer lebih kecil.

`tools/serve_web.py` sudah memilih sidecar `<berkas>.br` / `<berkas>.gz` bila
ada, jadi skrip ini cukup dijalankan sekali setelah ekspor. Tanpa sidecar,
permintaan browser yang menerima `br` tetapi server tanpa modul brotli jatuh
ke tanpa kompresi sama sekali (lihat catatan Phase 12).

Pemakaian:
    python scripts/perf/precompress_web.py build/web-release
    python scripts/perf/precompress_web.py build/web-release --formats br
    python scripts/perf/precompress_web.py build/web-release --remove

Brotli memakai modul Python `brotli` bila ada, kalau tidak CLI `brotli`
(kualitas 11, window 22 - jendela 22 didukung semua browser). gzip memakai
zlib level 9. Berkas yang sidecar-nya lebih baru dari sumber dilewati
kecuali --force.
"""
from __future__ import annotations

import argparse
import gzip
import os
import shutil
import subprocess
import sys
import time

EXTENSIONS = {".wasm", ".pck", ".js", ".html", ".json", ".svg", ".css", ".txt"}


def _brotli_compress(raw: bytes) -> bytes | None:
	try:
		import brotli  # type: ignore
	except ImportError:
		brotli = None
	if brotli is not None:
		return brotli.compress(raw, quality=11, lgwin=22)
	exe = shutil.which("brotli")
	if exe is None:
		return None
	proc = subprocess.run([exe, "-q", "11", "-w", "22", "-c"], input=raw,
	                      stdout=subprocess.PIPE, stderr=subprocess.PIPE)
	if proc.returncode != 0:
		print("brotli gagal: " + proc.stderr.decode("utf-8", "replace"), file=sys.stderr)
		return None
	return proc.stdout


def _collect(root: str) -> list[str]:
	files: list[str] = []
	for dirpath, _dirnames, filenames in os.walk(root):
		for name in filenames:
			path = os.path.join(dirpath, name)
			ext = os.path.splitext(name)[1].lower()
			if ext in EXTENSIONS and not name.endswith((".br", ".gz")):
				files.append(path)
	return sorted(files)


def _mib(n: int) -> str:
	return "%.2f MiB" % (n / 1048576.0)


def main() -> int:
	ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
	ap.add_argument("directory", nargs="?", default="build/web-release")
	ap.add_argument("--formats", default="br,gz", help="sidecar yang dibuat (default br,gz)")
	ap.add_argument("--force", action="store_true", help="tulis ulang walau sidecar lebih baru")
	ap.add_argument("--remove", action="store_true", help="hapus sidecar, bukan membuat")
	args = ap.parse_args()

	root = os.path.abspath(args.directory)
	if not os.path.isdir(root):
		print("direktori tidak ditemukan: " + root, file=sys.stderr)
		return 2
	formats = [f.strip() for f in args.formats.split(",") if f.strip()]
	files = _collect(root)

	if args.remove:
		removed = 0
		for path in files:
			for fmt in formats:
				sidecar = path + "." + fmt
				if os.path.isfile(sidecar):
					os.remove(sidecar)
					removed += 1
		print("dihapus: %d sidecar" % removed)
		return 0

	rows: list[tuple[str, int, int, int]] = []
	failed = 0
	for path in files:
		raw_size = os.path.getsize(path)
		sizes = {"br": 0, "gz": 0}
		for fmt in formats:
			sidecar = path + "." + fmt
			if not args.force and os.path.isfile(sidecar) and os.path.getmtime(sidecar) >= os.path.getmtime(path):
				sizes[fmt] = os.path.getsize(sidecar)
				continue
			with open(path, "rb") as fh:
				raw = fh.read()
			t0 = time.time()
			if fmt == "br":
				body = _brotli_compress(raw)
				if body is None:
					print("brotli tidak tersedia - lewati " + os.path.basename(path), file=sys.stderr)
					failed += 1
					continue
			elif fmt == "gz":
				body = gzip.compress(raw, compresslevel=9, mtime=0)
			else:
				continue
			with open(sidecar, "wb") as fh:
				fh.write(body)
			sizes[fmt] = len(body)
			print("  %-28s %-2s %8.2f%%  %5.1f dtk" % (
				os.path.basename(path), fmt, 100.0 * len(body) / max(1, raw_size), time.time() - t0))
		rows.append((os.path.basename(path), raw_size, sizes["br"], sizes["gz"]))

	print("")
	print("%-30s %12s %12s %12s" % ("berkas", "mentah", "br q11", "gz -9"))
	tot_raw = tot_br = tot_gz = 0
	for name, raw, br, gz in rows:
		print("%-30s %12s %12s %12s" % (name, _mib(raw), _mib(br) if br else "-", _mib(gz) if gz else "-"))
		tot_raw += raw
		tot_br += br
		tot_gz += gz
	print("%-30s %12s %12s %12s" % ("TOTAL", _mib(tot_raw), _mib(tot_br), _mib(tot_gz)))
	return 1 if failed else 0


if __name__ == "__main__":
	sys.exit(main())
