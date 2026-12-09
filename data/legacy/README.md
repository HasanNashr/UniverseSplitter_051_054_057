# Legacy contract (`data/legacy`)

Machine-readable contract of the **legacy Vector Valley web game** (Rust → WASM),
extracted for the Godot port. The legacy checkout is the source of truth and is
only ever read; nothing in this directory is hand-authored game data.

- Contract version: `legacy-v1` (`contract_version` in every document)
- Schema version: `1.0.0`
- Schema: [`schema/v1.schema.json`](schema/v1.schema.json)
- Extractor: [`tools/extract_legacy.py`](../../tools/extract_legacy.py)
- Oracle: [`tools/legacy_oracle.mjs`](../../tools/legacy_oracle.mjs)
- Validator: [`tests/fixtures/legacy/validate.mjs`](../../tests/fixtures/legacy/validate.mjs)

## Documents (`v1/`)

| File | Contents |
|---|---|
| `manifest.json` | Contract name/version, SHA-256 of every legacy source file and generated document, record counts. Written last. |
| `maps.json` | 8 maps: id, slug, name, tile grid (flat row-major, 16 px tiles), spawn, tile histogram, tile legend (0–11), collision rules. |
| `entities.json` | NPCs, trainers, portals, signs, chests, pushable crates, pressure plates, gates, enemies; NPC schedules; derived world graph; per-map counts; save-bit layout. |
| `dialogues.json` | Every static dialogue page: NPC lines/repeat lines, path-action texts, sign texts, chest texts, with stable ids. |
| `party.json` | Starting roster and base stats, jobs, per-job skill trees (cost + prerequisite), mastery skills, equipment, talismans, status effects. |
| `items_skills.json` | Deduplicated skill catalog (kind, AP cost, power, status, owners), consumables, shop rules, starting supplies, coin rewards. |
| `flags.json` | Story flag bits (with verbatim source docs), merge rules, side-quest stages, progress keys (`sq`, `vg`, `fc`), chest flag sources. |
| `quests.json` | Main quest text ladder, side quest, vector gate, forest current, harbor dot-product puzzle, east-crystal cutscene, quest items. |
| `progression.json` | JP economy, level formula, mastery unlock, equipment/talisman slots, supplies, story/puzzle progression. |
| `formulas.json` | Movement, collision, interaction, camera, battle, field combat, encounter, trainer AI, crates, clock, vision, cutscene, vector math. Every rule is backed by a verbatim source snippet asserted at extraction time. |
| `save_codec.json` | `stage_state` v1 wire format + golden cases, job-progress v1/v2 codec, server save DTO (field names only). |

`v1/traces/` holds seeded oracle traces (movement and battle), generated from
the real WASM by `tools/legacy_oracle.mjs --write`.

## Stable ids

Ids are namespaced strings and never depend on JSON array position for lookup:

```
map:00-kampung-vektor
npc:00-kampung-vektor:00-kakek-vektor
trainer:01-hutan-titik:00
portal:00-kampung-vektor:00
sign:05-menara-prisma:01
chest:01-hutan-titik:00
crate:02-danau-titik:00
plate:02-danau-titik:00
gate:01-hutan-titik:1
enemy:01-hutan-titik:00
dlg:npc:01-hutan-titik:00
dlg:path:00-kampung-vektor:00
skill:tebas
job:0-penebas
ally:00-vektor
equipment:1
talisman:1
```

The numeric suffix after the map slug is the **legacy index**. For enemies and
trainers that index is also the save bit (`save_bit.global_offset`), so keep
array order stable when extending the legacy data.

## `stage_state` v1

```
v1|f=<flags>|e=<enemy bits>|t=<trainer bits>|c=<crate groups>|coins=<n>|tonics=<n>|chart=<0|1>|report=<0|1>|sq=<n>|vg=<0|1>|fc=<n>
```

- `e`/`t` are one bit per enemy/trainer, maps concatenated in map order.
- `c` is one group per map joined with `/`; each group is `x,y` pairs joined with `;`.
- Missing keys keep their default (`sq`, `vg`, `fc` read as 0 in old saves); unknown
  keys are ignored; invalid values fall back/clamp exactly as documented in
  `save_codec.json`.
- Fresh value at spawn: `v1|f=0|e=000000000000000000000000|t=000000000|c=//5,8/////|coins=10|tonics=1|chart=0|report=0|sq=0|vg=0|fc=0`.

The codec section also documents job progress (`{"v":2,"jp":4x4,"learned":4x4}`)
and the `/api/login` + `/api/save` DTOs. **No credentials, password hashes,
session tokens or databases are part of this contract.**

## Commands

Run from the Godot project root (`vector-valley-godot`):

```bash
# Re-extract (reads the sibling legacy checkout, writes data/legacy/v1 only)
python tools/extract_legacy.py

# Verify data/legacy/v1 is up to date with the legacy checkout (CI-friendly)
python tools/extract_legacy.py --check

# Schema + cross-file + golden validation (no legacy checkout needed)
node tests/fixtures/legacy/validate.mjs

# Oracle: load the legacy WASM in memory and verify the contract + replay traces
node tools/legacy_oracle.mjs

# Regenerate the seeded traces after an intentional legacy change
node tools/legacy_oracle.mjs --write
```

The legacy checkout is discovered from `--legacy-root`, `$VECTOR_VALLEY_LEGACY`,
or the sibling directory `../UniverseSplitter_051_054_057`. The oracle needs
Node 18+ and the legacy `public/pkg/game_wasm.js` + `game_wasm_bg.wasm`.

## Guarantees and how they are proven

- **Deterministic**: no timestamps, absolute paths or locale-dependent
  formatting; keys are sorted. `--check` re-runs the extraction and compares
  byte-for-byte with the committed JSON.
- **Traceable**: every record carries a `source` pointer; the manifest hashes
  every legacy file read.
- **Honest**: hand-encoded formulas assert their exact source snippet. If the
  legacy code changes, extraction fails instead of emitting stale numbers.
- **Independent**: `tools/legacy_oracle.mjs` drives the real compiled WASM
  (`initSync({ module: bytes })`, no HTTP server, no database) and compares live
  engine output (minimap tiles/landmarks, party/jobs/equipment, supplies,
  puzzles, codec round-trips, NPC schedules, seeded movement and battle traces)
  against the extracted JSON.

## Porting notes

- Map index is save identity (`map_id` is the index as a string); do not
  reorder maps.
- Enemy/trainer array order is save-bit identity; append new entries only.
- Tile ids are legacy semantic ids, not atlas frames. Collision is rule-based:
  tiles `1` and `6` are solid, out-of-bounds is solid, closed gates and crates
  block too.
- The battle, movement and codec golden traces in `v1/traces/` are the parity
  baseline for the Godot implementation.
