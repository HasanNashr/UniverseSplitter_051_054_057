#!/usr/bin/env python3
"""Package an exported Godot Web build into a versioned deploy directory.

Copies every exported artifact into deploy/v<version>/, then writes
checksums.sha256 and build-info.json. The output directory is meant to be
committed as-is; serve it with deploy/serve.py.

Usage:
    python3 deploy/package_release.py \
        --build-dir build/web-release --version 0.14.0 \
        --preset "Web Release" --godot-version 4.7.2.stable

The source commit defaults to `git rev-parse HEAD` of the current checkout;
pass --commit to record a different baseline.
"""
from __future__ import annotations

import argparse
import datetime
import hashlib
import json
import shutil
import subprocess
import sys
from pathlib import Path


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with open(path, "rb") as fh:
        for chunk in iter(lambda: fh.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def git(*args: str) -> str:
    try:
        return subprocess.check_output(["git", *args], text=True).strip()
    except (OSError, subprocess.CalledProcessError):
        return ""


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--build-dir", default="build/web-release")
    parser.add_argument("--version", required=True, help="release version, e.g. 0.14.0")
    parser.add_argument("--out", default="", help="output dir (default deploy/v<version>)")
    parser.add_argument("--preset", default="Web Release")
    parser.add_argument("--godot-version", default="4.7.2.stable")
    parser.add_argument("--commit", default="", help="source commit (default: git HEAD)")
    parser.add_argument("--branch", default="", help="source branch (default: git branch)")
    parser.add_argument("--force", action="store_true", help="replace an existing release dir")
    args = parser.parse_args()

    build = Path(args.build_dir)
    if not build.is_dir():
        parser.error(f"build directory not found: {build}")
    out = Path(args.out) if args.out else Path("deploy") / f"v{args.version}"
    if out.exists():
        if not args.force:
            parser.error(f"{out} already exists (use --force to replace)")
        shutil.rmtree(out)
    out.mkdir(parents=True)

    files: dict[str, dict[str, object]] = {}
    sizes: list[int] = []
    for src in sorted(p for p in build.iterdir() if p.is_file()):
        dst = out / src.name
        shutil.copy2(src, dst)
        size = dst.stat().st_size
        sizes.append(size)
        files[src.name] = {"bytes": size, "sha256": sha256_file(dst)}

    commit = args.commit or git("rev-parse", "HEAD")
    branch = args.branch or git("rev-parse", "--abbrev-ref", "HEAD")
    info = {
        "name": "Vector Valley (Godot Web)",
        "version": args.version,
        "release_path": out.as_posix(),
        "export_preset": args.preset,
        "godot_version": args.godot_version,
        "renderer": "GL Compatibility",
        "threads": False,
        "source_commit": commit,
        "source_branch": branch,
        "packaged_at": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "artifact_note": "Generated Godot Web export; do not edit by hand. Re-export and re-package instead.",
        "files": files,
    }
    (out / "build-info.json").write_text(json.dumps(info, indent=2) + "\n", encoding="utf-8")

    lines = [f"{meta['sha256']}  {name}" for name, meta in sorted(files.items())]
    with open(out / "checksums.sha256", "w", encoding="utf-8", newline="\n") as fh:
        fh.write("\n".join(lines) + "\n")

    total = sum(sizes)
    print(f"packaged {len(files)} files, {total} bytes -> {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
