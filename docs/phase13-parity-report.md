# Phase 13 - Parity dan regression final

Status: suite otomatis dan golden parity **lulus penuh**; smoke Web Chromium
**lulus**; perangkat fisik dan browser non-Chromium **blocked**. Tidak ada isu
P1 data/korakness yang tersisa. Tanggal: 10 Des 2026.
Worktree: `vector-valley-godot-p13`, branch `phase13-parity`, baseline
`226173e`. Godot 4.7.2.stable.steam.ed1daf0bf.

## Ringkasan

| Item | Hasil |
|---|---|
| 9 suite Godot + harness parity | 1513 checks, 0 gagal |
| Golden legacy (stage_state, job-progress, movement, battle) | 23/23 result ID lulus (`evidence/phase13/parity_results.json`) |
| Save compatibility v1 -> v2 + critical path | 6 result ID lulus (P13-SAVE-01..05, P13-CRIT-01) |
| Web export + Chromium | boot, judul, lapangan, menu 8 tab, file simpan IndexedDB |
| Perangkat fisik (controller, mobile), Firefox/Safari | blocked - tidak tersedia di lingkungan ini |

## Cara mereproduksi

Fresh checkout belum punya cache `.godot` (gitignored), jadi impor dulu:

```bash
GODOT="D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe"
"$GODOT" --headless --path . --import
"$GODOT" --headless --path . -s tests/world/run_tests.gd
"$GODOT" --headless --path . -s tests/math/run_tests.gd
"$GODOT" --headless --path . -s tests/rpg/run_tests.gd
"$GODOT" --headless --path . -s tests/cinematics/run_tests.gd
"$GODOT" --headless --path . res://tests/ui/TestRunner.tscn
"$GODOT" --headless --path . res://tests/combat/CombatTestRunner.tscn
"$GODOT" --headless --path . res://tests/cinematics/CinematicRunner.tscn
"$GODOT" --headless --path . res://tests/vfx/VfxTestRunner.tscn
"$GODOT" --headless --path . res://tests/rpg/RpgUiTestRunner.tscn
"$GODOT" --headless --path . -s tests/parity/run_parity.gd
```

`tests/parity/run_parity.gd` menulis ulang `evidence/phase13/parity_results.json`
secara deterministik (hash berkas sama pada dua kali jalan: `2378e117...`).

## Hasil suite (headless)

| Result ID | Suite | Hasil |
|---|---|---|
| P13-SUITE-MATH | `tests/math/run_tests.gd` | 199 lulus, 0 gagal |
| P13-SUITE-WORLD | `tests/world/run_tests.gd` | 372 lulus, 0 gagal |
| P13-SUITE-RPG | `tests/rpg/run_tests.gd` | 254 checks, 0 gagal |
| P13-SUITE-COMBAT | `tests/combat/CombatTestRunner.tscn` | 154 checks, 0 gagal |
| P13-SUITE-UI | `tests/ui/TestRunner.tscn` | 117 checks, 0 gagal |
| P13-SUITE-RPGUI | `tests/rpg/RpgUiTestRunner.tscn` | 67 checks, 0 gagal |
| P13-SUITE-CINE-DATA | `tests/cinematics/run_tests.gd` | 93 checks, 0 gagal |
| P13-SUITE-CINE-SCENE | `tests/cinematics/CinematicRunner.tscn` | 77 checks, 0 gagal |
| P13-SUITE-VFX | `tests/vfx/VfxTestRunner.tscn` | 157 checks, 0 gagal |
| P13-PARITY | `tests/parity/run_parity.gd` | 23 checks, 0 gagal |

## Golden legacy vs Godot

`evidence/phase13/parity_results.json` menyimpan expected/actual per result ID.
Sumber golden: `data/legacy/v1` (kontrak beku dari engine legacy).

| Result ID | Kasus legacy | Hasil Godot |
|---|---|---|
| P13-CONTRACT-01 | 10 berkas kontrak vs `manifest.json` | sha256 + ukuran cocok (setelah normalisasi CRLF), kasus 6/7 |
| P13-SS-01 | `legacy-pre-sidequest` | 10 field + `expected_encoded` cocok |
| P13-SS-02 | `legacy-pre-vectorgate` | 10 field + `expected_encoded` cocok |
| P13-SS-03 | `bits-and-crate-on-plate` | 12 field + `expected_encoded` cocok |
| P13-SS-04 | `clamps-and-invalid` | 10 field + `expected_encoded` cocok |
| P13-SS-05 | `unknown-keys-and-missing` | 10 field + `expected_encoded` cocok |
| P13-SS-06 | `map-relative-crate` | 11 field + `expected_encoded` cocok |
| P13-SS-FRESH | fresh spawn | string sesuai dokumen; DTO default (32,112) dan spawn peta 0 (112,96) keduanya cocok |
| P13-JP-01 | `v1-empty` | diterima, learned nol |
| P13-JP-02 | `v2-valid` | diterima, JP 5 / learned bit 0 |
| P13-JP-03 | `reject-jp-over-max` | ditolak, state tidak berubah |
| P13-JP-04 | `reject-wrong-version` | ditolak, state tidak berubah |
| P13-JP-05 | `reject-missing-prerequisite` | ditolak, state tidak berubah |
| P13-JP-06 | `reject-unaffordable-learned` | ditolak, state tidak berubah |
| P13-JP-07 | `reject-out-of-tree-bit` | ditolak, state tidak berubah |
| P13-MOV-01 | `movement.seed1` 360 frame | max dx/dy 0,0005 px, max ds 0,000000, 0 frame buruk, final (99,490; 110,971; 97,900) |
| P13-BTL-01 | `battle.seed7` 568 frame | 0 mismatch, outcome `won`, enemy HP 0, ally HP [77,70,120,75], reward 5 koin sekali |

## Save compatibility dan critical path

| Result ID | Bukti |
|---|---|
| P13-SAVE-01 | v1 stage_state + job progress diimpor, disimpan ke envelope v2, dimuat ulang: stage_state identik dengan `expected_encoded`, posisi (161,5; 4998,0), spotted_count, dan job progress pulih |
| P13-SAVE-02 | `legacy_raw` tetap utuh setelah simpan ulang; revisi basi/duplikat ditolak; data baru dapat dimuat |
| P13-SAVE-03 | penulisan slot 2 tidak mengubah slot 1; profil lain tidak bisa membaca slot profil asal |
| P13-SAVE-04 | slot rusak dilaporkan (tidak disembunyikan); envelope versi tak dikenal dan berkunci kredensial ditolak tanpa merusak slot valid |
| P13-SAVE-05 | job v1 array -> v2 learned nol, v2 persis, payload rusak dipertahankan mentah dan tidak membuang stage yang baik, restore ditolak saat battle |
| P13-CRIT-01 | tangga quest utama 4 tahap: teks objektif sesuai kontrak legacy dan flags/posisi/map bertahan pada save/load di setiap checkpoint |

## Smoke Web (Chromium, build Web QA)

Export `--export-release "Web QA" build/web/index.html` berhasil dengan
template 4.7.2.stable. Served via `tools/serve_web.py`, dibuka Chromium
lewat CDP:

- Judul tampil, tombol Mainkan membuka lapangan Kampung Vektor dengan HUD,
  minimap, dan panel quest.
- `M` membuka menu hub 8 tab (Jurnal, Peta, Inventori, Perlengkapan,
  Skill & Job, Regu, Setelan, Simpan) dengan data party 90/70/120/75.
- `K` di lapangan menampilkan "Dunia tersimpan (K)." dan menulis
  `vector_valley_proof_save.json` ke IndexedDB `/userfs` (diverifikasi via CDP).
- Bukti: `evidence/phase13/web-01-title.png`, `web-02-field.png`,
  `web-03-menu.png`.

Tidak diverifikasi di Web: memuat kembali simpanan lewat tombol Continue
setelah reload (sintesis fokus keyboard di harness browser tidak stabil;
keberadaan berkas simpan sudah terbukti), ukuran viewport mobile Web, dan
audio yang benar-benar terdengar.

## Matriks parity per baris

Kolom "Hasil" memakai `pass`, `partial` (inti lulus, sub-acceptance belum),
`not_run` (belum dikerjakan) dan `blocked` (perangkat tidak ada). Nomor baris
mengikuti urutan `docs/migration/MIGRATION_MATRIX.md`.

| # | Sistem | Result ID | Hasil | Bukti / catatan |
|---|---|---|---|---|
| M01 | Boot/title/auth | P13-M01 | partial | P13-SUITE-UI (scene judul, tombol Mainkan), P13-WEB-SMOKE. Slot picker 3 slot dan `/api/login` belum ada di port Godot -> not_run; auth server belum diport |
| M02 | World graph | P13-M02 | pass | P13-SUITE-WORLD: kontrak region, reachability, rute 8 peta |
| M03 | Tilemap/collision | P13-M03 | pass | P13-SUITE-WORLD: collision 12x12, jumlah sel, portal, NPC. Perbandingan visual per tile tidak dilakukan |
| M04 | Player movement | P13-M04 | pass | P13-MOV-01: 360 frame, 0 frame buruk. Held-input/focus-loss belum masuk trace |
| M05 | Camera/project | P13-M05 | pass | P13-SUITE-WORLD: clamp, lerp, snap, resize math |
| M06 | NPC/interactions | P13-M06 | pass | P13-SUITE-WORLD: dialog Kakek, flags, rute normal |
| M07 | Objective/minimap | P13-M07 | pass | P13-SUITE-WORLD: minimap dan objective hint |
| M08 | Dialogue | P13-M08 | partial | Logika lulus P13-SUITE-WORLD; tampilan 3 ukuran layar belum diuji ulang |
| M09 | Cutscene | P13-M09 | pass | P13-SUITE-CINE-DATA + P13-SUITE-CINE-SCENE |
| M10 | Story flags | P13-M10 | pass | P13-SUITE-RPG, P13-CRIT-01, flags dunia |
| M11 | Side quest | P13-M11 | pass | P13-SUITE-WORLD: side quest dan boss |
| M12 | Chests/crate/puzzles | P13-M12 | pass | P13-SUITE-WORLD: peti, gerbang, crate, pelat |
| M13 | Enemy generation/encounter | P13-M13 | partial | P13-SUITE-COMBAT (encounter) + P13-SUITE-WORLD. Timing spawn alami di lapangan belum diverifikasi ulang |
| M14 | Combat state & turn | P13-M14 | pass | P13-SUITE-COMBAT + P13-BTL-01 |
| M15 | Skill/action/timing | P13-M15 | pass | P13-SUITE-COMBAT |
| M16 | Rewards/defeat | P13-M16 | pass | P13-SUITE-COMBAT |
| M17 | Party/status | P13-M17 | pass | P13-SUITE-RPG |
| M18 | Equipment/talisman | P13-M18 | pass | P13-SUITE-RPG + P13-SUITE-RPGUI |
| M19 | Job progression/tree | P13-M19 | pass | P13-JP-01..07 + P13-SUITE-RPG |
| M20 | Inventory/shop | P13-M20 | pass | P13-SUITE-RPG + P13-SUITE-RPGUI |
| M21 | Vector sum gate | P13-M21 | pass | P13-SUITE-MATH |
| M22 | Hutan currents | P13-M22 | pass | P13-SUITE-MATH |
| M23 | Harbor dot product | P13-M23 | pass | P13-SUITE-MATH |
| M24 | Other math | P13-M24 | pass | P13-SUITE-MATH (aturan linalg) |
| M25 | Save/server | P13-M25 | partial | P13-SAVE-01..05, P13-CRIT-01 lulus lokal; simpan Web ke IndexedDB terbukti. Transport server/HTTP dan picker 3 slot belum diport -> not_run |
| M26 | Menus full screen | P13-M26 | partial | P13-SUITE-UI + menu Web lulus; visual 1280/844/390 belum diuji ulang sesi ini |
| M27 | HUD/combat mobile | P13-M27 | partial | Target sentuh 390x844/844x390 lulus di P13-SUITE-VFX; visual perangkat nyata belum |
| M28 | Audio | P13-M28 | partial | Audio director cutscene diuji suite; output suara tidak bisa diverifikasi headless -> not_run |
| M29 | Gamepad/touch | P13-M29 | blocked | Controller fisik tidak ada; tidak ada tes gamepad sintetis. Keyboard tervalidasi UI/Web |
| M30 | HD-2D/animations | P13-M30 | partial | P13-SUITE-VFX: shader, tier, partikel, hook. Parity visual HD-2D penuh belum dibandingkan |
| M31 | New extensions | P13-M31 | not_run | Fitur setelah parity (jadwal, cuaca, fast travel); tidak diminta untuk parity |

Ringkas: 21 `pass`, 8 `partial`, 1 `blocked`, 1 `not_run`.

## Perangkat dan lingkungan

| Lingkungan | Hasil | Keterangan |
|---|---|---|
| Windows native headless | pass | seluruh suite di atas |
| Chromium Web (desktop) | pass | smoke: judul, lapangan, menu, simpan IndexedDB |
| Firefox / Safari | blocked | tidak tersedia di lingkungan ini |
| Controller fisik | blocked | tidak ada perangkat; tes sintetis pun belum ada |
| Mobile fisik (Android/iOS) | blocked | tidak ada perangkat; hanya matematika layout yang diuji |
| Auth/server HTTP | not_run | server legacy tidak diport ke proyek Godot ini |

## P1 tersisa

**Tidak ada P1 yang terbukti tersisa.** Semua golden legacy (stage_state 6,
job-progress 7, movement, battle), save compatibility, critical path, dan
suite Godot lulus tanpa kegagalan data atau korakness. Tidak ada perbaikan
`core/**`/`scripts/**` yang diperlukan pada fase ini.

Gap non-P1 yang dilaporkan terbuka (bukan data loss/softlock):

1. Slot picker 3 slot dan alur login/auth server belum ada di build Godot
   (M01/M25). Penyimpanan 3 slot + profil sudah ada di `RpgSaveStore`, baru
   UI/transport yang belum. Dampak: pengguna hanya memakai slot default.
2. Muat ulang simpanan Web lewat Continue setelah reload belum terbukti
   (sintesis input harness, bukan bukti bug). Berkas simpan IndexedDB sudah
   terbukti ada.
3. Playthrough kontinu tanpa teleport dari Game Baru sampai ending belum
   selesai; critical path dibuktikan lewat checkpoint suite + save/load.
4. Perbandingan visual pada 1280x720, 844x390, 390x844 dan perangkat fisik
   belum dijalankan ulang sesi ini.

## Catatan lingkungan

- `node tests/fixtures/legacy/validate.mjs` melaporkan 10 error hash manifest
  di checkout Windows ini. Itu artefak `core.autocrlf=true`: isi yang
  dinormalisasi LF cocok dengan manifest (dibuktikan P13-CONTRACT-01), dan
  skema serta invariant lintas berkas lulus. Bukan drift kontrak dan bukan P1.
- Laporan playtest browser pada versi sebelumnya (8 wilayah, rute cerita,
  crate, puzzle, combat, save/load posisi (161; 4998; 96), kontrol sentuh
  390x844) tidak dijalankan ulang di sesi ini dan tidak diklaim sebagai hasil
  baru; yang diverifikasi ulang hanya smoke Web di atas.
