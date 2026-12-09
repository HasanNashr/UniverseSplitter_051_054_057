# Phase 9 - Migrasi delapan wilayah dan konten cerita

Status: selesai untuk seluruh kontrak dunia `data/legacy/v1` (maps, entities,
dialogues, quests, flags). Basis: branch `phase9-world`, baseline `6e227d3`.

## Cakupan

| # | Wilayah | Peta | Peran |
|---|---|---|---|
| 0 | Kampung Vektor | 64x48 | Kakek, cutscene, awal |
| 1 | Hutan Titik | 160x160 | Peti kunci, teka-teki arus, gerbang timur |
| 2 | Danau Titik | 96x96 | Peti dorong ke lempeng, gerbang batu |
| 3 | Gua Proyeksi | 96x96 | Penjaga Kristal (ending) |
| 4 | Reruntuhan Resonansi | 96x96 | Peti Relik Gema |
| 5 | Menara Prisma | 96x96 | Gerbang Vektor |
| 6 | Pasar Titik | 96x96 | Peti Kenang-kenangan |
| 7 | Pelabuhan Titik | 96x96 | Bagan pelabuhan, Juru Catat, bos |

Graf dunia sama dengan legacy: `0-1`, `1-2`, `2-3`, `2-6`, `3-4`, `4-5`, `6-7`.
14 portal dua arah, 33 NPC, 20 papan, 4 peti, 4 gerbang, 24 musuh, 9 trainer,
1 peti dorong dan 1 lempeng.

## Arsitektur

| Berkas | Isi |
|---|---|
| `core/world/story_director.gd` | Aturan cerita murni: dialog, peti, path action, gerbang, tiga teka-teki, side quest, bos, peti dorong |
| `scripts/world/world_defs.gd` | Pembaca kontrak legacy lengkap (peta, entitas, dialog, quest, flag) |
| `scripts/world/world_state.gd` | State dunia; kebenaran legacy ada di `RpgStageState` (f/e/t/c/koin/tonik/chart/report/sq/vg/fc) plus `RpgParty` untuk HP |
| `scripts/world/world_controller.gd` | Gerak tabrakan, portal, interaksi E/P, encounter, jembatan battle, rute |
| `scripts/world/world_view.gd` | Render berlapis 240x160: terrain/air/props/aktor/kanopi, peti, gerbang, lempeng, peti dorong |
| `scripts/world/hud.gd`, `minimap.gd` | HUD quest/koin/tonik/side quest, panel battle, minimap 8 wilayah |
| `scenes/world/WorldPhase9.tscn` | Scene masuk Phase 9 |

Integrasi lewat API publik yang sudah ada: `RpgCatalog`, `RpgStageState`,
`RpgParty`, `VectorGate`, `ForestCurrent`, `HarborChart`, `BattleController`.

## Gerbang dan flag

| Wilayah | Gerbang | Syarat |
|---|---|---|
| Hutan (1) | id 1 | `FLAG_KEY` |
| Danau (2) | id 2 | Peti dorong di atas lempeng |
| Menara (5) | id 3 | `vg == 1` (resultan 4,5) |
| Pelabuhan (7) | id 1 | `FLAG_BLESSING` (Juru Catat, butuh QUEST+KEY+RELIC+TOKEN) |

Flag cerita u8: QUEST 1, ENDING 2, KEY 4, RELIC 8, TOKEN 16, BLESSING 32,
SHELL 64, CUTSCENE_EAST 128.

## Konten cerita

- Quest utama "Kristal di Timur" dengan tangga teks legacy (ending > key >
  quest > default).
- Teka-teki arus hutan: baca papan mengaktifkan `fc=1`; dua arus dijumlahkan;
  jawaban benar `fc=2` dan 20 koin sekali.
- Gerbang Vektor: tiga suku dijumlahkan, jawaban hanya diterima dekat papan,
  sekali, dan tidak pernah membocorkan resultan.
- Bagan pelabuhan: dot product 2, hanya dekat Kapten Perahu; laporan butuh
  penjaga pelabuhan kalah dan membayar 30 koin sekali.
- Side quest "Gema yang Hilang": Bantu menerima (`sq=1`), bos Gema Karang
  hanya muncul saat aktif, kalah (`sq=2`), serah terima (`sq=3`) membayar
  25 koin + 1 tonik sekali.
- Peti: KEY, RELIC, TOKEN, SHELL; peti yang sudah dibuka tidak bisa dibuka dua
  kali setelah reload (flag adalah sumber kebenaran).

## Tes headless

`godot --headless --path . -s tests/world/run_tests.gd` -> **372 passed, 0 failed**.
Tes Phase 9 yang ditambahkan:

- `region-contract`: 8 peta, graf, jumlah entitas, dialog tiap NPC/papan/peti,
  seluruh bagian quest dan bit flag.
- `region-reachability`: NPC/papan terjangkau dari spawn; dengan gerbang
  terbuka seluruh portal/peti/musuh/trainer/lempeng/peti dorong terjangkau.
- `region-routes`: rute gerak nyata (BFS + tabrakan) dari spawn ke setiap
  portal (14) dan setiap NPC (33) di 8 wilayah.
- `gates`: tutup/buka per flag, `closed_gate_at` memblokir, gerbang Danau
  mengikuti peti, gerbang Menara mengikuti `vg`, gerbang teluk mengikuti
  `FLAG_BLESSING`.
- `puzzles-9`: tolak saat jauh, tolak salah, terima benar sekali; arus hutan;
  bagan pelabuhan.
- `side-quest-boss`: bos tersembunyi sebelum aktif, battle bos deterministik
  menang, `sq` maju, hadiah sekali.
- `no-drift`: encode `stage_state` identik setelah reload dan setelah
  mengunjungi ulang 8 wilayah; muatan Phase 4 lama tetap termigrasi.
- `full-story`: rute checkpoint penuh sampai `FLAG_ENDING` dan side quest
  selesai.

Suite lain: combat 154, math 199, RPG 254 - semuanya lulus.

## QA Web

Build Web QA (debug, `qa_bridge`) diekspor ke `build/phase9/` dan disajikan di
`http://127.0.0.1:3205/`. Karena `project.godot` tidak boleh diubah, ekspor QA
dibuat dari salinan proyek sementara yang hanya mengganti main scene ke
`res://scenes/world/WorldPhase9.tscn`.

Bukti di `evidence/phase9/`:
- `web-1280x720.png`, `web-844x390.png`, `web-390x844.png`
- `web-1280x720-pelabuhan.png` setelah `window.__vvCmd('region:7')`
  (state: `map=7`, `map_name=Pelabuhan Titik`)
- `native-1280x720/`, `native-844x390/`, `native-390x844/` dari scene native.

Pada 390x844 tampilan letterbox berat (dunia 3:2 di layar portrait) tetapi HUD
tidak terpotong.

## Batas yang diketahui

- Trainer berpatroli statis (titik patroli sebagai posisi); AI pengejar musuh
  80 px/garis pandang dari legacy belum disimulasikan penuh - encounter terjadi
  saat kontak dan trainer saat terlihat dalam kerucut.
- Cutscene timur (`FLAG_CUTSCENE_EAST`, pan kamera) termasuk deliverable
  cinematic Phase 10, belum diport di sini.
- Jadwal NPC (`schedules.json`) belum dijalankan.
