# Phase 3 evidence - renderer A/B

- `web/` - authoritative Web (Chromium) captures: matched-state pairs of
  renderer A (layered 2D) and B (ortho 3D) for stations 00-14 of the
  Kampung/Hutan route, plus `capture_manifest.json`.
- `native/` - development captures from native runs (many repeated route
  loops; not authoritative, kept as raw logs of the parity route).
- `metrics.json` - build size, boot, Web frame p50/p95, parity and scene stats.

Decision and analysis: `docs/phase3-renderer-ab.md`.
