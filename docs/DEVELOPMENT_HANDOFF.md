# Vector Valley - development handoff (fresh session)

Concise, verified handoff so a new agent can resume without the old
conversation. Written at checkpoint `5499642`+ (see "Git checkpoint").

## M10.9 · Integrasi combat final

Baca [laporan M10.9](M10_9_FINAL_INTEGRATION.md) untuk matriks closeout.
Compact 844x390 + teks 150% sudah diperbaiki: command/timing tidak terpotong,
skill panel tidak menutupi namaplate, weakness/HP/Break/numeric preview dan
empat diagram vektor tetap dapat diakses. `BattleV2Smoke` 0 failures di
compact150, compact100, 1280x720, 1366x768, 1920x1080 dan fallback.
`Phase15Runner` kini 26/0 (menunggu close 0,12 s dengan deadline 1 s tanpa
mengubah asersi); selisih combat 312 vs 310 berasal dari dua asersi backend
tambahan pada `--require-backend=rust`.

Production Web Rust: battle Pengawas menang (+5 koin, +2 JP), save/load UI,
reload browser dan restore PASS. Web GDScript fallback: battle/reward/return
dan save/load UI/reload PASS; re-save setelah kemenangan tidak diuji. Windows
Rust release final: battle dan return PASS. Audio normal desktop/Web nonzero;
gate audio hanya headless (`DisplayServer.get_name() != "headless"`).
Ekspor final ada di `build/m10.9/exports/`; bukti di `build/m10.9/closeout/`.
PerfRunner 159/4 tetap didefer ke M11. Tidak ada commit/push.

## M10.8 · Combat balancing

Baca [laporan balance](M10_8_BALANCE.md). Biaya mastery diedit di
`resources/legacy/items_skills.tres`; Bram tetap 3 AP. Probe dapat
diulang dengan `res://tests/combat/CombatTestRunner.tscn -- --m108-balance`
dan save uji terisolasi. Artifact Rust M10.7 dipertahankan. Lanjutkan
verifikasi produksi pada milestone berikutnya setelah arahan direktur.

## M10.7 · Arus Penjaga

Hadapi Arus Penjaga di Pelabuhan Titik. Bandingkan API dan HANTAM di
fase pertama, lalu perhatikan perubahan sumbu Pusaran pada kebangkitan.
Gunakan BISA untuk meredam Pusaran atau isi gauge dengan skill Berat
untuk memicu Break. Pengantar vektor dan diagram M10.6 menjelaskan
perbedaan komponen dan bonus. [Matriks fase](M10_COMBAT_DESIGN.md#m107--arus-penjaga).

Jalankan `res://tests/combat/CombatTestRunner.tscn -- --m107 --require-backend=rust`
di proyek dengan ekstensi, atau backend gdscript pada proyek fallback.
Hasil dan bukti visual dicatat di handoff agen.

## M10.6 · Feedback pendidikan

Pada skill vektor pertama, pengantar dapat ditutup dengan Paham atau
dengan membuka Diagram vektor. Gunakan tombol diagram berulang untuk
membaca Resultan, Skalar, Hasil kali titik dan Proyeksi. Gulir panel
skill untuk membaca rincian tanpa meninggalkan pertempuran. Matematika
dan bonus daya ditampilkan terpisah. [Cakupan](M10_COMBAT_DESIGN.md#m106--cakupan-feedback-pendidikan).

## M10.5 · Sikap musuh dan counterplay

Mulai dari [matriks musuh](M10_COMBAT_DESIGN.md#m105--sikap-musuh-dan-respons-pemain).
Di Hutan Titik, tunggu Lumut Liar memilih Bertahan lalu bandingkan arah
API dan BISA. Bakar dari API membuka Kuncup untuk serangan berikutnya.
Di Danau Titik, BISA meredam Arus balik lewat Racun. Saat lawan memilih
Serang, perhatikan nama target sebelum elak atau parry. Log dan screenshot
tercatat di [handoff agen](AGENT_HANDOFF.md#m105--sikap-musuh-dan-counterplay).

## M10.4 · Karakter, skill dan job

Di Hutan Titik, gunakan BISA Lina lalu preview TEBAS Vektor saat Racun
masih aktif. HANTAM BESI Bram dapat mengisi gauge Lumut Liar dari 0 ke 3.
Setelah giliran musuh memicu Break, bandingkan ANGIN dan PULIH Sari.
Profil dapat diedit di `core/tuning/game_tuning.tres`. [Matriks dan
rumus](M10_COMBAT_DESIGN.md#m104--peran-regu-skill-dan-job).

Pakai `CombatTestRunner.tscn -- --m104 --require-backend=rust` atau
`--require-backend=gdscript` di proyek tanpa ekstensi. DLL debug M10.4
dibangun ulang. Web fallback memakai data final. Web Rust perlu modul
baru untuk menguji M10.4. Lihat batas verifikasi di handoff agen.

## M10.3 · Visualisasi vektor Battle V2

Buka **Skill → Diagram vektor** pada skill M10.2. Tekan tombol berulang untuk
melihat Resultan, Skalar, Dot product, Proyeksi, lalu kembali ke ringkasan.
Bandingkan API dan BISA pada Lumut Liar atau Roh Danau. Aktifkan satu Boost
untuk melihat perubahan panjang panah skalar. Tombol Gunakan tetap di bawah
area gulir. Diagram mengikuti skill yang disorot dan digambar tanpa animasi.

Lihat bagian M10.3 di [handoff agen](AGENT_HANDOFF.md) untuk hasil per
platform, screenshot dan reproduksi. Ekspor produksi penuh serta peringatan
audio saat keluar masih mengikuti catatan M10.2.

## M10.1–M10.2 · 2026-12-17

Mulai dari [desain, matriks dan demo](M10_COMBAT_DESIGN.md). Coba API/BISA
dan TEBAS/HANTAM pada Lumut Liar dan Roh Danau. Medan, sumbu, vektor skill
dan batas bonus ada di `core/tuning/game_tuning.tres`. Nilai batas 0
mengembalikan perilaku lama. Build ulang ekstensi setelah mengambil kode
agar DLL lama tidak melewatkan perhitungan di BattleState. Jalankan scene
`res://tests/combat/CombatTestRunner.tscn -- --require-backend=rust`
dengan save sementara. Gunakan `--require-backend=gdscript` di proyek
tanpa ekstensi. Opsi tes memeriksa backend, tidak menggantinya.

Windows dan Edge menjalankan kedua jalur. Lihat [hasil dan batas
verifikasi](AGENT_HANDOFF.md#m101m102--2026-12-17) dan
`Vector_Valley_M10_1_2_Review.zip`. Tunggu review direktur atas cap,
tempo dan kejelasan panel sebelum melanjutkan.

## R6 Rust final acceptance (2026-12-17)

Rust runs the M0–M9 presentation natively and in the browser (Chrome/Chromium
and a Firefox smoke), the fresh main and full playthroughs reach the ending,
and all repeatable suites pass on the Rust debug DLL. Mobile landscape
844×390 works with the touch d-pad. Web Rust is a release candidate; the
continuous browser route, the full Firefox matrix and deployment headers
remain open. `Web Release` (GDScript) stays the recovery preset. Full matrix,
runner notes and the gdext 0.5.5/0.5.6 review are in the
[R6 agent checkpoint](AGENT_HANDOFF.md#r6-rust-final-acceptance-2026-12-17).

## GodotRust stabilization (2026-12-16)

The stabilization work starts from `54da206` on `GodotRust`. Godot 4.8
Compatibility is the engine for this branch. The Windows backend uses gdext
0.5.6 with API 4.7. F5 and the milestone exports share the Vector Flow,
Battle and Exploration V2 presentation and regional M8/M9 settings.
`Web GDScript Fallback` is the milestone export with extension support off.
The original `Web Release` preset remains available as the production
recovery path. See [Rust build and hosting](RUST_BUILD.md),
[the stabilization review](RUST_STABILIZATION_REVIEW.md),
[migration coverage](RUST_MIGRATION_COVERAGE.md) and the latest
[agent checkpoint](AGENT_HANDOFF.md#rust-stabilization-checkpoint-2026-12-16).

## Landscape-only policy (2026-12-13)

Active development targets landscape only: 1280x720 design resolution, with
1920x1080 and 1366x768 mandatory and 960x540/mobile landscape secondary.
Desktop and landscape WebAssembly are primary. Portrait (e.g. 390x844) is
deferred: existing portrait code and tests stay, but portrait is not a release
gate and must not constrain landscape composition. `project.godot` handheld
orientation is landscape; `scenes/boot/OrientationNotice.tscn` shows a
non-blocking rotate hint in portrait on web/mobile. See AGENTS.md and the M3.11
entry in [Agent handoff](AGENT_HANDOFF.md) for the battle composition work.

## M2 continuation

[M2.6 checkpoint](AGENT_HANDOFF.md#m26-visual-polish-checkpoint) records the visual polish and final native, browser and performance verification. The next action is Development Lead review of `Vector_Valley_M2_6_Visual_Polish.zip`.

[Agent handoff](AGENT_HANDOFF.md) holds the current M2 evidence and reproduction instructions. The remaining sections preserve the M1 context. For the current parity matrix, use [V2 parity](V2_PARITY_CHECKLIST.md). Continue using the opt-in flag, and wait for Development Lead review before starting M3.

## 1. Project architecture

Educational JRPG, Godot 4.7.2, GDScript, Compatibility renderer, WebAssembly
export. Gameplay logic is a faithful port of a legacy web build whose contract
lives in `data/legacy/v1/` (`maps.json`, `entities.json`, `party.json`,
`items_skills.tres`, movement traces). Those files are authoritative and must
not be changed for presentation work.

Layers:

- `core/combat/battle_state.gd` - pure battle engine (AP, Break, Boost,
  damage, turn order). `core/tuning/game_tuning.gd` - tuning values.
- `scripts/world/` - world controller/state/view, region layout, player
  movement. `scripts/battle/` - battle UI and arena. `scripts/ui/` - Vector
  Flow menu (legacy) and `scripts/ui/v2/` - V2 presentation.
- `scenes/world/regions/*.tscn` - region scenes: `Terrain`/`Water` are the
  authoritative collision layers; `VisualTerrain`/`Decor` are presentation.
- `scenes/ui/` legacy menu, `scenes/ui/v2/` V2 menu, `scenes/battle/` battle.
- `resources/characters/` SpriteFrames; `assets/source/` untouched artwork
  packs; `docs/` manifests and checklists; `tests/` suites and capture
  runners; `tools/` bake/build tools.

## 2. Git checkpoint

- Branch `godot-engine`; latest local checkpoint before this handoff was
  `081b157` "Handoff V2 dan checkpoint pekerjaan setelah 2358fe5".
- The M1 V2 page work in this session is uncommitted in the working tree;
  nothing is pushed.
- `project.godot` has an uncommitted machine-generated diff (features 4.7 ->
  4.8 and a reformatted InputMap) that was NOT created by the agent; it is
  left untouched and uncommitted.
- M2 integration (2026-12-12): the recovered M2 patch is applied to this
  working tree (uncommitted), plus local fixes in
  `scripts/world/world_proof.gd` (lazy battle/cinematic/puzzle loads) and
  `scripts/world/region_layout.gd` (template ownership). PerfRunner is green
  (149/0, world load 362-370 ms). Nothing is committed or pushed.

## 3. Completed development milestones

- Phases 1-15 core game: 8 regions, story, combat, math puzzles, RPG systems,
  save/load, cinematic/audio, web performance, continuous playthrough.
- Asset pipeline Vol.1-2 + editor-first refactor of world/menu/entities.
- Vol.3 combat assets (props, enemy/boss SpriteFrames, VFX), Vol.4A party
  battle animations, Vol.5 battle backgrounds, Vol.6/6BC Vector Flow artwork
  and shell rebuild, Vol.7A forest props, Vol.7B forest path atlas.
- Hutan Titik visual terrain migration (Vol.3 atlases, collision untouched).

## 4. Vector Flow V2 architecture

- `scenes/ui/v2/VectorFlowMenuV2.tscn` - full-viewport composition
  (navigation x40-270, content x300-750, artwork x720-1280 at 1280x720),
  `VectorFlowNavigationV2.tscn`, `VectorFlowTransitionsV2.tscn`,
  `VectorFlowPartyV2.tscn`, `pages/VectorFlow{Inventory,Settings,Journal,Map}V2.tscn`.
- `scripts/ui/v2/vf_menu_v2.gd` - routing (`_pages` dict), meta, layout,
  artwork wipe, `goto_page()`, open/close; `vf_navigation_v2.gd` - rail with a
  per-frame wedge; `vf_party_v2.gd`, `vf_inventory_v2.gd`, `vf_settings_v2.gd`,
  `vf_journal_v2.gd`, `vf_map_v2.gd`.
- `resources/ui/vector_flow_v2_theme.tres` - reusable theme.
- V2 is a presentation layer over the same services; the legacy menu stays the
  production fallback (`vector_flow/use_v2` ProjectSetting, default false,
  wired in `scripts/boot/field.gd` and `scripts/world/world_proof.gd`).

## 5. Important scene and script paths

| Purpose | Path |
| --- | --- |
| Battle engine | `core/combat/battle_state.gd` |
| Battle UI | `scenes/battle/BattleScene.tscn`, `scripts/battle/battle_scene.gd` |
| Battle actor | `scenes/battle/ActorSlot.tscn`, `scripts/battle/actor_slot.gd` |
| Battle background | `scenes/battle/BattleBackground.tscn`, `scripts/battle/battle_background.gd` |
| Region layout | `scripts/world/region_layout.gd` |
| World view | `scripts/world/world_view.gd` |
| Legacy menu | `scenes/ui/VectorFlowMenu.tscn`, `scripts/ui/vf_menu.gd` |
| Legacy pages | `scripts/ui/vf_pages_world.gd`, `vf_pages_data.gd`, `vf_pages_system.gd` |
| V2 menu | `scenes/ui/v2/VectorFlowMenuV2.tscn`, `scripts/ui/v2/vf_menu_v2.gd` |
| Parity checklist | `docs/V2_PARITY_CHECKLIST.md` |
| Asset docs | `docs/ASSET_MANIFEST.md`, `docs/ASSET_PRODUCTION_REQUESTS.md` |

## 6. Implemented V2 menu pages

All eight: Regu, Inventori, Perlengkapan, Skill & Job, Jurnal, Peta, Setelan,
Simpan.

## 7. Remaining V2 menu pages

None. The remaining V2 work is M2: browser re-verification of every page after
a fresh Web QA export, then deciding whether to enable `vector_flow/use_v2` by
default. The legacy menu remains the production fallback until then.

## 8. Legacy gameplay services to reuse

- `VfData.shared()` - menu snapshot (allies, hp, equipment, coins, tonics,
  `map_info`, `main_quest_text`, `portrait_path`, `menu_illustration`).
- `RpgSession.shared()` - `party` (hp, max_hp, effective_stats, primary_job,
  secondary, equipped, talisman, skill_list, jobs.to_dict()), `catalog`
  (job_name, skill_by_id, equipment_entry, talisman_entry, map_name,
  mastery_threshold, jp_per_level), `inventory` (use_preview, use_tonic,
  buy_preview, buy_tonic, coins, tonics), `journal` (main_quest, side_quest,
  puzzles, bestiary_entries, map_entries, discovered_maps), `stage`.
- AudioService.director for music/SFX volume; `VfMotion` for reduced motion.

## 9. Known bugs and limitations

- V2: all 8 pages exist; the newest three (Perlengkapan, Skill & Job, Simpan)
  were verified natively through the capture harness with real input, not yet
  in the browser. Buy tonic wired but untested; text scale and cue audio are
  session-level (same as legacy, no persistent config).
- 1920x1080 V2 layout has unused vertical space; the editor preview clips the
  third skill row.
- Hutan Titik rectangular clearings remain (map topology); the forest path
  edge family has no variants for water adjacency.
- Rejected Vol.4A states keep static fallbacks (Vektor attack, Lina attack,
  Bram defeat, Sari cast).
- Battle interface is still the legacy dashboard layout.
- `project.godot` carries an unexplained editor-written diff (see section 2).

## 10. WebAssembly status

- Web QA export works; V2 menu open/switch/close was verified in Chromium
  earlier (logs in `evidence/continuation/web/`).
- For the fresh 4.8 M2 Web QA export and browser evidence, see the agent handoff.
- Native viewport strategy: project keeps a 1280x720 logical viewport
  (canvas_items + expand); compact-layout tests disable content scaling.

## 11. Testing commands

Always set `VV_QA_SAVE_ROOT` to a disposable native Windows path first
(e.g. `E:/Hermes/cache/scratch/vv_qa_saves`).

```
godot --headless --path . -s res://tests/world/run_tests.gd            # 444
godot --headless --path . -s res://tests/world/run_region_layout_tests.gd  # 671
godot --headless --path . -s res://tests/world/run_region_terrain_tests.gd # 335922
godot --headless --path . res://tests/combat/CombatTestRunner.tscn        # 154
godot --headless --path . res://tests/ui/TestRunner.tscn                  # 271
godot --headless --path . res://tests/ui/ModernBattleRunner.tscn          # 39
godot --headless --path . -s res://tests/math/run_tests.gd                # 199
godot --headless --path . -s res://tests/assets/run_pack_asset_tests.gd   # 475
godot --headless --path . res://tests/world/PlaythroughRunner.tscn -- --plan=main
godot --headless --path . res://tests/perf/PerfRunner.tscn                # 149/0
godot --path . --resolution 1280x720 res://tests/ui/V2ReadinessRunner.tscn -- --shot-dir=<dir>  # 78 checks
# V2 visual capture:
godot --path . res://tests/benchmark/V2Capture.tscn -- --shot-dir=<dir> --page=party
```

## 12. Artwork inventory and pending requests

Accepted: Vol.1-2 pack art, Vol.3 enemies/VFX/props revision, Vol.4A party
battle animations (partial), Vol.5 battle backgrounds (4 regions), Vol.6 menu
illustrations (4), Vol.7A forest props (14), Vol.7B path atlas.

Pending from the art team (see `docs/ASSET_PRODUCTION_REQUESTS.md`):
party walk/run, revised Vektor attack / Lina attack / Bram defeat / Sari cast,
enemy/boss battle art matching identities, battle backgrounds for regions 4-7,
complete forest/dungeon/interior terrain libraries, wildflower/mushroom 1x
revisions, forest path water-adjacent variants.

## 13. Editor-first requirements

Static content in `.tscn`/`.tres`, behaviour in GDScript, tuning in
`@export`/Resources. Native Control/TextureRect/TileMapLayer/SpriteFrames/
AnimationPlayer nodes. Runtime must read saved editor scenes and never
overwrite them. Tools that regenerate content need `--force`.

## 14. Exact next implementation tasks

1. ~~Perlengkapan V2~~ - done (`VectorFlowGearV2.tscn`, `vf_gear_v2.gd`).
2. ~~Skill & Job V2~~ - done (`VectorFlowJobsV2.tscn`, `vf_jobs_v2.gd`).
3. ~~Simpan V2~~ - done (`VectorFlowSaveV2.tscn`, `vf_save_v2.gd`).
4. Re-test all pages in the browser after a fresh Web QA export; then decide
   on enabling V2 by default.
5. Battle Interface V2 (contextual commands, compact resources, turn order,
   targeting, Break/Boost readability).

## 15. Prioritized backlog

- **M1**: Complete Equipment, Skill & Job, and Save V2 pages. (done)
- **M2**: Complete V2 interaction testing, WebAssembly verification, and production readiness review. Keep activation opt-in until authorized.
- **M2.6**: Contextual Vector Flow V2 visual polish. Implemented and verified locally, awaiting visual acceptance.
- **M3**: Battle Interface V2. Starts after M2.6 visual acceptance.
- **M4**: Exploration HUD and game feel.
- **M5**: Regional environment completion.
- **M6**: Game feel, audio and living world. Provisionally accepted as functionally complete; performance optimization deferred to M11 (budgets unchanged, PerfRunner not passing).
- **M7**: Character sprite and animation. In progress: presentation consistency, animation recovery, equipment attachment readiness and refreshed artwork request packages.
- **M11**: Performance recovery (deferred dependency-graph optimization; see the M6.10 measurements in the agent handoff).
