#!/usr/bin/env python3
"""Backup/restore rehearsal for a SQLite save database on a DISPOSABLE copy.

The source database is opened read-only and never written. The rehearsal:

  1. hashes the source before and after (must be unchanged),
  2. takes a consistent backup with the sqlite3 backup API,
  3. verifies the backup (integrity_check, per-table counts, content digest),
  4. damages a second disposable copy on purpose,
  5. restores the backup over the damaged copy and verifies it matches.

Nothing here touches a production database or server: point --source at a
copy (or read-only file) and keep --workdir disposable.

Usage:
    python3 deploy/db_rehearsal.py \
        --source path/to/game.db --workdir E:/Hermes/cache/scratch/vv_db_rehearsal
"""
from __future__ import annotations

import argparse
import hashlib
import shutil
import sqlite3
import sys
from pathlib import Path


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with open(path, "rb") as fh:
        for chunk in iter(lambda: fh.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def tables(con: sqlite3.Connection) -> list[str]:
    rows = con.execute("SELECT name FROM sqlite_master WHERE type='table' ORDER BY name").fetchall()
    return [r[0] for r in rows]


def table_digest(con: sqlite3.Connection, table: str) -> tuple[int, str]:
    """Row count and order-independent digest of a table's content."""
    rows = con.execute(f'SELECT * FROM "{table}"').fetchall()
    normalized = sorted(repr(r) for r in rows)
    digest = hashlib.sha256("\n".join(normalized).encode("utf-8")).hexdigest()
    return len(rows), digest


def snapshot(path: Path) -> tuple[str, dict[str, dict[str, object]]]:
    """Integrity, table counts and digests for one database file."""
    con = sqlite3.connect(f"file:{path.as_posix()}?mode=ro", uri=True)
    try:
        try:
            integrity = con.execute("PRAGMA integrity_check").fetchone()[0]
            details: dict[str, dict[str, object]] = {}
            for table in tables(con):
                count, digest = table_digest(con, table)
                details[table] = {"rows": count, "sha256": digest}
        except sqlite3.DatabaseError as exc:  # badly damaged file: report, don't crash
            return f"malformed: {exc}", {}
        return integrity, details
    finally:
        con.close()


def take_backup(source: Path, target: Path) -> None:
    """Consistent online backup through the sqlite3 backup API (read-only src)."""
    src = sqlite3.connect(f"file:{source.as_posix()}?mode=ro", uri=True)
    dst = sqlite3.connect(target)
    try:
        src.backup(dst)
    finally:
        dst.close()
        src.close()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", required=True)
    parser.add_argument("--workdir", required=True)
    args = parser.parse_args()

    source = Path(args.source).resolve()
    work = Path(args.workdir).resolve()
    if not source.is_file():
        parser.error(f"source not found: {source}")
    work.mkdir(parents=True, exist_ok=True)
    for name in ("backup.db", "restored.db"):
        (work / name).unlink(missing_ok=True)

    before = sha256_file(source)
    integrity, expected = snapshot(source)
    print(f"source      : {source}")
    print(f"sha256      : {before}")
    print(f"integrity   : {integrity}")
    for name, meta in expected.items():
        print(f"  table {name}: rows={meta['rows']} sha256={meta['sha256']}")

    backup = work / "backup.db"
    take_backup(source, backup)
    if snapshot(backup) != (integrity, expected):
        print("ERROR: backup does not match source snapshot", file=sys.stderr)
        return 1
    print(f"\nbackup OK   : {backup} ({backup.stat().st_size} bytes) matches source")

    # Damage a disposable copy, prove it is broken, then restore over it.
    damaged = work / "restored.db"
    shutil.copy2(backup, damaged)
    with open(damaged, "r+b") as fh:
        fh.truncate(max(4096, damaged.stat().st_size // 2))
    broken_integrity, broken_tables = snapshot(damaged)
    if broken_integrity == "ok" and (broken_integrity, broken_tables) == (integrity, expected):
        print("ERROR: damage did not change the database", file=sys.stderr)
        return 1
    print(f"\ndamaged copy: integrity={broken_integrity} (expected to differ)")

    shutil.copy2(backup, damaged)  # the actual restore step
    if snapshot(damaged) != (integrity, expected):
        print("ERROR: restored copy does not match source snapshot", file=sys.stderr)
        return 1
    print(f"restore OK  : {damaged} matches source after restore")

    after = sha256_file(source)
    if after != before:
        print("ERROR: source database changed during rehearsal!", file=sys.stderr)
        return 1
    print(f"\nsource unchanged after rehearsal: sha256={after}")
    print("REHEARSAL PASSED")
    return 0


if __name__ == "__main__":
    sys.exit(main())
