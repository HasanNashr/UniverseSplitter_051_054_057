# Phase 15 - Production Quality Upgrade (checkpoint)

Baseline: `226173e` di branch `godot-engine`. Dokumen ini mencatat
milestone yang sudah selesai dan sisa pekerjaan agar bisa dilanjutkan
tanpa mengulang.

## Selesai

### A. World art (tahap awal)

- `assets/world/terrain/` berisi master Aseprite asli
  (`terrain.aseprite`, 3 layer: ground/detail/object), generator Lua
  (`gen_terrain.lua`), atlas `terrain.png` 192x16 (12 tile x 16px), dan
  metadata `terrain.json`.
- 12 tile ditulis tangan lewat kode: rumput, pohon, es, angin, rumput
  tinggi, jalan, air, bunga, reruntuhan, warung, dermaga, pasir.
- `scripts/world/world_art.gd` memuat atlas Aseprite lebih dulu dan
  memakai painter prosedural hanya sebagai fallback.
- `ART_STYLE.md` dibuat (kanvas, palet, aturan bentuk, penamaan,
  checklist penerimaan).
- Bukti sebelum/sesudah (1280x720, build lama di 3200 vs build baru di
  3201): `evidence/phase15/before-kampung-fair.png`,
  `after-kampung-fair.png`, `before-hutan-fair.png`, `after-hutan-fair.png`.
- Commit `7f5671e`, sudah di-push.

Review vision atas atlas: bentuk terbaca dan palet konsisten; catatan
terbuka: shading pohon masih dangkal, air masih didominasi noise, tile es
kurang jelas identitasnya. Screenshot final setelah penyesuaian terakhir
berstatus **pending review** karena vision timeout.

## Sisa pekerjaan

### A. World art lanjutan

- [ ] Actor sheets di Aseprite: pemain 4 arah (idle/walk 2 frame),
  NPC per varian, musuh, trainer, peti, portal.
- [ ] Variasi rumput per wilayah, prop foreground/background, bayangan
  pohon di tanah, animasi air (2-3 frame), atmosfer dan landmark.
- [x] Pass kualitas terrain: kanopi berlapis di Kampung/Danau, air
  dengan riak panjang berkontras rendah plus bayangan di bawah riak,
  dan tile es dengan facet serta retakan bergaris terang. Pohon Hutan
  dikembalikan identik (diverifikasi 0 piksel berbeda). Grid atlas
  15x64 tidak berubah sehingga TileSet tetap valid; world 372 dan
  penjaga tileset 13 lulus; hasil in-game direview.
- [ ] Tile transisi tepi air/jalan dan varian pohon tambahan (review
  visual: tepi masih keras, aset masih berulang).
- [ ] Jaga collision, koordinat, portal, dan progression (suite world
  harus tetap 372 lulus).
- [x] Prasyarat tile terrain editable: TileSet tersimpan di
  `assets/world/terrain/terrain_tileset.tres` (regenerasi dengan
  `godot --headless --path . -s tools/build_terrain_tileset.gd`), layer
  air sudah terpisah (`Water` TileMapLayer), dan penjaga drift di
  `tests/world/run_terrain_tileset_tests.gd` (13 pemeriksaan: atlas vs
  konstanta `WorldArt` vs id tile `maps.json`). Baking tile ke scene
  tetap belum dilakukan karena sumber kebenaran masih `maps.json`.

### B. Vector Flow UI 2.0

- [ ] Mockup/storyboard dari paket master plan sebagai acuan.
- [ ] ComfyUI TIDAK berjalan di host ini (`127.0.0.1:8188` tidak
  merespons); artwork karakter belum dibuat. Jangan memperbesar portrait
  piksel kecil.
- [ ] Rombak `vf_hub.gd`, `vf_menu.gd`, `vf_theme.gd`, `vf_motion.gd`,
  `vf_pages_data.gd`, `vf_title.gd`: komposisi asimetris, indikator
  seleksi jelas, tipografi artistik, transisi geometris.
- [ ] Hapus teks teknis, simbol rusak, ruang kosong berlebih.

### C. Combat presentation

- [ ] `battle_arena.gd`/`battle_scene.gd` menjadi battlefield RPG penuh.
- [ ] Sprite seluruh regu dan musuh, animasi idle/serang/kena/skill/
  Break/Boost/menang, lingkungan per wilayah.
- [ ] Jangan ubah battle engine dan rumus damage (combat suite 154 harus
  tetap lulus).

### D. Educational experience

- [x] Panel input teka-teki in-game (F) untuk gerbang vektor, arus
  hutan, dan bagan pelabuhan (Phase 13).
- [ ] Grid koordinat, panah vektor, komponen X/Y, visualisasi soal, dan
  feedback kesalahan yang mendidik di dalam panel.
- [ ] Jangan membocorkan jawaban dan jangan mengubah aturan legacy.

### E. Mobile dan kenyamanan

- [x] Kontrol sentuh (d-pad, A, F, P, menu) dan judul yang menyesuaikan
  layar sempit.
- [ ] Layout portrait dan landscape yang dirancang khusus; skala kamera,
  area kosong, ukuran HUD, touch target, turn order, keterbacaan.
- [x] HUD dunia disembunyikan saat menu pause terbuka (sebelumnya panel
  misi, minimap, dan petunjuk kontrol menimpa menu) dan dipulihkan saat
  menu ditutup.
- [x] Playthrough kontinu Game Baru -> ending tanpa teleport/manipulasi
  state via `res://tests/world/PlaythroughRunner.tscn`: `--plan=main`
  (3411 tick) dan `--plan=full` (9218 tick; 8 wilayah, semua puzzle,
  side quest/boss) PASS "no teleport or state writes", ending tercapai.
- [ ] Verifikasi kompatibilitas save dan integrasi akun/server legacy
  tanpa menyentuh DB produksi.

### F. Workflow

- [x] Aseprite CLI dan Godot CLI dipakai untuk aset dan verifikasi.
- [ ] ComfyUI untuk artwork karakter: terblokir sampai server 8188
  dijalankan (butuh persetujuan karena instalasi/model besar).
- [ ] Parallel subagents: belum dipakai untuk Phase 15; ada agen lain
  yang aktif di worktree yang sama selama sesi, jadi pekerjaan dilakukan
  serial agar tidak saling menimpa.

## Verifikasi yang sudah dijalankan

- Suite Godot penuh hijau sebelum milestone art: math 199, world 372,
  RPG core 254, combat 154, UI 117, RPG UI 67, cinematic data 93,
  cinematic scene 77, VFX 157.
- Setelah integrasi tileset: world 372 lulus, 0 gagal.
- Build Web Release disajikan di port 3200; build QA di 3201.
- Verifikasi ulang penuh (10 Des 2026): import bersih; math 199, RPG core
  254, world 372, region layout 671, UI 117, combat 154, RPG UI 67, VFX
  157, cinematic scene 77, Phase15 26, modern battle 34, modern save 14,
  modern story 9, save continuity 174, perf 76; playthrough main dan full
  PASS. Menu Vector Flow direview visual pada 1280x720, 844x390, dan
  390x844.
- Setelah TileSet tersimpan dipakai runtime: world 372 dan region layout
  671 tetap lulus, playthrough main tetap 3411 tick (identik).
- Web QA segar di Chromium headless (localhost, WASM tanpa kompresi):
  kanvas siap 735 ms; frame p50/p95 5,6/5,6 ms (400 frame, maks 5,9);
  boot pertama tanpa error konsol; tanpa overflow pada 1280x720,
  844x390, dan 390x844; mulai game, gerak, buka/tutup menu berjalan.
  Headless bukan benchmark perangkat nyata, jadi ini baseline.
