# Vector Valley - development status, roadmap and requirements

## Current status

- Engine: Godot 4.7.2, Compatibility renderer, WebAssembly support kept.
- Core game complete and green: 8 regions, story, combat engine, math
  puzzles, RPG progression, save/load, continuous playthrough to the ending
  (main and full plans PASS).
- Latest regression (this snapshot): UI 271, combat 154, modern battle 39,
  math 199, world 444, region terrain 335922, playthrough main and full PASS.
- Vector Flow V2 presentation prototype: 5 of 8 pages implemented
  (Regu, Inventori, Setelan, Jurnal, Peta). The remaining three
  (Perlengkapan, Skill & Job, Simpan) are disabled in the V2 navigation and
  use the legacy menu. V2 is behind the `vector_flow/use_v2` ProjectSetting
  (default false); the legacy menu is the production fallback.
- WebAssembly V2 interaction verified earlier (menu open, character switch,
  close, return to exploration). The newest pages have not been re-exported.

## Completed milestones (recent)

- Asset pipeline Vol.1-Vol.2, terrain quality pass, editor-first refactor.
- Vol.3 combat pack: props revision, enemy/boss SpriteFrames, 9 VFX strips
  (4 mapped to real SkillKinds), regional terrain benchmarks.
- Vol.4A party battle animations: per-character SpriteFrames, 6 of 7
  animations accepted per character (rejected: Vektor attack, Lina attack,
  Bram defeat, Sari cast).
- Vol.5 battle backgrounds: 3-layer architecture with per-region presets for
  Kampung, Hutan, Danau, Gua.
- Vol.6/6BC Vector Flow artwork and shared shell rebuild; V2 prototype.
- Vol.7A forest props (14 accepted) composed into Hutan Titik; Vol.7B forest
  path atlas integrated into Hutan's VisualTerrain; Hutan visual terrain
  migration.

## Roadmap (next meaningful steps)

The prioritized backlog M1-M7 lives in `docs/DEVELOPMENT_HANDOFF.md`:
M1 remaining V2 pages (Perlengkapan, Skill & Job, Simpan), M2 V2 interaction
testing + WebAssembly verification + production activation, M3 Battle
Interface V2, M4 exploration HUD/game feel, M5 regional environments,
M6 character animations, M7 audio and polish.

## Remaining technical requirements

- V2: 3 pages + battle interface + browser re-verification.
- Reproducible WebAssembly battle harness through ordinary progression.
- HUD/minimap readability improvements.
- Regional terrain integration for regions other than Hutan/Kampung.

## Remaining artwork requirements (external team)

- Party walk/run field animations; revised Vektor attack, Lina attack,
  Bram defeat, Sari cast.
- Enemy/boss battle art matching identities (Crystal Slime has no enemy).
- Battle backgrounds for regions 4-7 (Reruntuhan, Menara, Pasar, Pelabuhan).
- Complete forest/dungeon/interior terrain libraries and forest path edge
  variants; wildflower and mushroom 1x revisions.
- Vector Flow menu illustrations beyond the four accepted (optional alt
  Vektor was rejected).

## Git checkpoint

- Latest local checkpoint: `2358fe5` "Checkpoint pengembangan Vol.5-Vol.7B
  dan halaman Inventori V2" (branch `godot-engine`). Not pushed.
- Uncommitted working-tree changes exist (V2 pages Jurnal/Peta/Setelan,
  inventory/settings fixes, shell/background work) - see `git status`.
