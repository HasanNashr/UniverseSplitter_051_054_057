# Phase 13 parity harness

Golden comparison between the Godot port and the frozen legacy v1 contract
(`data/legacy/v1`). Every check has a stable result ID referenced by the
parity matrix in `docs/phase13-parity-report.md`.

## Run

```bash
godot --headless --path . -s tests/parity/run_parity.gd
```

The script exits with code 1 on any failure and writes
`evidence/phase13/parity_results.json` (deterministic: no timestamps or
absolute paths, so the same inputs produce a byte-identical file).

## Result IDs

| ID | What it compares |
|---|---|
| `P13-CONTRACT-01` | every generated contract file against `manifest.json` sha256 + byte size, and the 6/7 case counts |
| `P13-SS-01..06` | the six `stage_state` golden cases: every documented expected field, `expected_encoded`, and decode(encode) stability |
| `P13-SS-FRESH` | documented fresh spawn string; server DTO default position (32,112) vs map-0 spawn (112,96) |
| `P13-JP-01..07` | the seven job-progress cases: accept/reject, exact JP/learned matrices, v2 round-trip, no mutation on reject |
| `P13-MOV-01` | `traces/movement.seed1.json`: 360 frames replayed through `PlayerMover`, position tolerance 0.02 px, stamina 0.001 |
| `P13-BTL-01` | `traces/battle.seed7.json`: 568 frames replayed through `BattleReplay`, outcome, HP, reward settled once |
| `P13-SAVE-01` | legacy v1 stage + jobs import, v2 slot save and reload restore the exact state |
| `P13-SAVE-02` | `legacy_raw` survives a resave; stale/duplicate revisions rejected |
| `P13-SAVE-03` | slot 1/2 and two profiles stay isolated |
| `P13-SAVE-04` | corrupt slot reported; unknown version and credential envelopes rejected |
| `P13-SAVE-05` | job v1/v2 import exact; bad payload preserved raw; rejected during battle |
| `P13-CRIT-01` | main-quest ladder matches legacy text and survives save/load at every checkpoint |

## Notes

- The CRLF working tree (`core.autocrlf=true`) is normalized to LF before
  hashing so line endings do not look like contract drift; the raw working
  tree hash differs from the manifest on Windows checkouts by design.
- The movement trace tolerance is the same as `tests/world/run_tests.gd`
  (0.02 px), justified by the millipixel quantization of the oracle trace.
