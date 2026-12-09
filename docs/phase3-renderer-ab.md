# Phase 3 - Renderer A/B (Kampung/Hutan)

Status: **keputusan diambil**. Baseline field HD-2D: **layered 2D (Renderer A)**.
3D orthographic tetap tersedia sebagai cabang presentasi opsional, bukan baseline.

- Engine: Godot 4.7.2 stable (Compatibility, Web single-thread).
- Build: preset `Web QA` (`qa_bridge`), disajikan di `http://127.0.0.1:3201/`.
- Scene uji: `scenes/render_ab/RenderAB.tscn` (A dan B dapat ditukar runtime, satu simulasi).
- Parity: `scenes/render_ab/ParityCheck.tscn` - **162 checks, 0 failures**.
- Metrik mentah: `evidence/phase3/metrics.json`.
- Screenshot: `evidence/phase3/web/` (30 pasangan state sama) dan `evidence/phase3/native/`.

## Ruang lingkup dan berkas

| Berkas | Isi |
|---|---|
| `scripts/render_ab/world_sim.gd` | Simulasi otoritatif: collision grid, gerak pemain, portal, flag, rute uji |
| `scripts/render_ab/ab_art.gd` | Tekstur pixel-art deterministik yang dipakai kedua renderer |
| `scripts/render_ab/renderer_2d.gd` | Renderer A: terrain/water TileMapLayer, props+actors y-sort, foreground canopy, local light, contact shadow, Camera2D |
| `scripts/render_ab/renderer_3d.gd` | Renderer B: Node3D, Camera3D ortho tilt 55, sprite billboard, prop low-poly primitif, 1 directional + 1 omni, blob shadow |
| `scripts/render_ab/ab_root.gd` | Root A/B, HUD, metrik frame, QA bridge (`window.__vvCmd`, `window.__vvShots`) |
| `scripts/render_ab/parity_check.gd` | Verifikasi koordinat/pivot/collision/route tanpa render |
| `scenes/render_ab/*.tscn` | Scene uji dan scene parity |

Project.godot: `run/main_scene` hanya sementara diarahkan ke `RenderAB.tscn` saat
ekspor Web QA; sesudahnya dikembalikan ke `res://scenes/boot/Main.tscn` (default
Phase 2 dipertahankan). Tidak ada perubahan project.godot lain.

## Metode

1. **Data asli, bukan rekonstruksi layar.** `data/legacy/v1/maps.json`
   (`tile_size_px: 16`, tiles 64x48 Kampung dan 160x160 Hutan) dan
   `entities.json` (NPC, musuh, pelatih, portal, gerbang, peti) dibaca langsung.
   Solid = tile `{1, 6}`, out-of-bounds solid, gate tertutup memblok.
2. **Simulasi terpisah dari visual.** `ABWorldSim` meniru konvensi Rust legacy:
   `player_pos` = top-left sel 16x16, pusat = `pos + (8,8)`, kotak collision
   `pos+(2,2)..pos+(13.9,13.9)`, sumbu X lalu Y, portal memakai pusat pemain.
   Kedua renderer hanya membaca state; tidak ada physics 3D terpisah.
3. **Rute uji sama.** Rute skrip: Kampung (spawn -> jalan -> kristal -> portal)
   -> Hutan (arrival -> sign -> papan/clue -> Penjaga Arus -> kolam -> peti ->
   gerbang -> portal balik) -> Kampung. Pathfinding BFS pada grid yang sama
   dengan collision, jadi rute benar-benar walkable dan menguji portal, air,
   gerbang, dan perpindahan map. Parity menjalankan rute sampai satu loop penuh
   (2 kali portal) tanpa gagal.
4. **Parity independen.** `parity_check.gd` menghitung ulang collision dari JSON
   mentah (bukan memanggil kode sim) lalu membandingkan 162 kondisi: ukuran map,
   spawn pivot, solid/OOB/gate, kotak collision, pivot aktor di kedua renderer
   (kaki = pusat sel + 8 pada Y/Z), pivot pemain, target kamera, fade canopy,
   material air, node kristal.
5. **Ukur di Web.** Kedua renderer diukur di sesi browser yang sama
   (Chromium via CDP, viewport 1280x720 DPR 1, mesin yang sama). Frame time
   diambil dari perekam `requestAnimationFrame` independen di halaman selama
   40 detik rute otomatis per renderer, ditambah p50/p95 internal engine.
6. **Screenshot state sama.** Capture mode membekukan simulasi, mengambil
   frame A, berpindah ke B, mengambil frame B, lalu kembali ke A. 30 PNG
   (15 stasiun x 2 renderer) ditinjau dengan vision.

## Hasil parity

```
PARITY RESULT: 162 checks, 0 failures
PARITY OK
```

Mencakup: 16px tile, spawn pivot, solid `{1,6}`, OOB solid, gate tertutup/terbuka
dengan `FLAG_KEY`, kotak 12x12, pivot aktor A/B identik, target kamera A/B
identik, fade canopy, shader air, node cahaya kristal, dan loop rute penuh.

## Build dan boot (Web QA)

| Komponen | Bytes | gzip -9 |
|---|---:|---:|
| index.wasm | 37.902.138 | 10.042.630 |
| index.pck | 1.432.952 | 156.464 |
| index.js | 315.645 | 78.479 |
| index.html | 5.462 | 2.207 |
| aset lain (png/worklet) | 1.579.358 | 80.345 |
| **Total** | **39.705.555** | **10.320.125** |

Transfer awal gzip ~10,3 MiB: lulus target PoC <=20 MiB. Boot (localhost,
HTTP tanpa kompresi): cold **4.873 ms**, warm terbaik **2.972 ms** (sampel lain
4.717 / 3.300 ms) - lulus target warm <=4 s dan cold <=8 s. Angka ini dari
harness browser bersama, bukan perangkat pengguna.

## Frame time Web (40 detik rute yang sama per renderer)

| Renderer | Frame n | p50 | p95 | max | mean | Engine p50/p95 | Draw call | Primitives |
|---|---:|---:|---:|---:|---:|---|---:|---:|
| A layered 2D | 7.093 | 5,6 ms | 5,6 ms | 216,7 ms | 5,64 ms | 5,56 / 5,56 ms | 19 | 5.112 |
| B ortho 3D | 7.054 | 5,6 ms | 5,6 ms | 255,6 ms | 5,67 ms | 5,56 / 5,56 ms | 29 | 12.360 |

Target PoC desktop p95 <=25 ms - keduanya lulus. Browser berjalan tanpa vsync
(~176 fps), jadi p95 = irama refresh, bukan batas GPU; angka ini menunjukkan
keduanya jauh di bawah budget, bukan bahwa B lebih cepat. `max` adalah hitch
satu kali (pembangunan scene saat pindah renderer/portal), bukan frame stabil.
Keduanya praktis seri pada mesin ini.

Statistik scene (dari engine): Kampung A 21 draw call / 3.610 primitives vs
B 43 / 12.332; Hutan A 19-31 / 3.542-6.652 vs B 20-39 / 66.342-66.730.
B memakai 2-10x primitives untuk hasil visual yang setara.

## Tinjauan visual (vision, pasangan state sama)

- **Air**: keduanya terbaca sebagai kolam dengan ripple. A memakai animasi shader
  pada tile air; B memakai plane ber-shader. B sedikit lebih terbaca karena
  memiliki band tepi lebih terang, tetapi keduanya masih hard-edge tanpa
  transisi shoreline.
- **Oklusi / foreground**: mekanisme fade canopy ada di keduanya dan diverifikasi
  oleh parity (alpha turun <0,9 saat pemain di bawah canopy). Pada still tidak
  ada kasus sprite tertutup canopy; ini belum dibuktikan secara visual bergerak.
- **Kristal lokal**: A jelas - PointLight2D + glow sprite terlihat di screenshot
  `02-kampung_crystal-a`. B awalnya tidak terlihat karena material ground
  unshaded mengabaikan OmniLight3D; ditambahkan glow billboard sebagai fallback
  low tier. Bukti Web untuk penambahan ini belum diambil ulang (lihat bawah).
- **Keterbacaan sprite**: keduanya marginal pada zoom 2x karena sprite 16px
  legacy. A dinilai 3/5, B 5/10 - sama-sama butuh outline/bayangan lebih kuat;
  tidak ada pemenang jelas. B paling lemah saat sprite pucat di atas air.
- **Portal**: B lebih menonjol (ring emissive), A terbaca sebagai prop statis.
  Ini keunggulan B yang nyata dan bisa diperbaiki di A dengan glow/outline.
- **Gerak pemain**: rute yang sama berjalan penuh di kedua renderer (loop,
  portal, gate) dan parity memverifikasi posisi/pivot identik.

## Keputusan

**Renderer A (layered 2D) sebagai baseline field HD-2D.**

Alasan berbasis bukti:

1. Performa seri (p50/p95 5,6 ms keduanya, p95 jauh di bawah 25 ms). B tidak
   memberikan keuntungan performa yang terukur.
2. B memakai primitives 2-10x lebih banyak dan draw call lebih tinggi untuk
   keterbacaan yang setara atau lebih buruk pada sprite.
3. Lighting lokal B lemah di Compatibility/Web: material unshaded tidak
   menerima cahaya, sehingga kristal butuh fallback sprite glow - keunggulan
   visual 3D berkurang justru pada elemen yang diuji.
4. Kompleksitas dan risiko migrasi lebih rendah di A: collision grid dan
   koordinat tetap domain 2D, tidak ada proyeksi kamera tambahan, sesuai
   spesifikasi HD-2D yang menjadikan layered 2D baseline vertical slice.
5. Keunggulan B (portal emissive) bersifat lokal dan dapat ditutup di A.

B tetap dipertahankan sebagai cabang presentasi opsional (`renderer:b`) untuk
eksperimen battle stage atau cinematic 3D nanti, bila ada kebutuhan artistik
yang jelas dan anggaran perangkat nyata.

## Sisa yang belum diuji

- Capture ulang build final: sesi browser bersama mulai men-throttle tab di
  belakang setelah beberapa reload, sehingga 30 screenshot Web yang tersimpan
  berasal dari build tepat sebelum glow kristal B dan visual gate ditambahkan.
  Semua angka frame diukur pada build sebelum perubahan kecil itu (satu quad
  glow tambahan); tidak ada pengukuran ulang final.
- Input latency, cold boot pada jaringan 20Mbps, Firefox/Safari, perangkat
  mobile fisik: `not_run`.
- Animasi air dan oklusi hanya dinilai dari still + parity, bukan video.
- Ukuran sprite 16px legacy membuat keterbacaan marginal di kedua renderer;
  perbaikan art (outline, bayangan, ukuran aktor) belum dikerjakan.

## Reproduksi

```bash
# parity (headless)
"D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe" \
  --headless --path . scenes/render_ab/ParityCheck.tscn

# jalankan scene A/B native (opsional: -- --renderer=b --autoroute --capture --log)
"D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe" \
  --path . scenes/render_ab/RenderAB.tscn --fixed-fps 60 --quit-after 9000 -- --capture --autoroute

# ekspor Web QA (arahkan sementara main_scene ke RenderAB.tscn, lalu pulihkan)
"D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe" \
  --headless --path . --export-debug "Web QA" build/render-ab/index.html
python -m http.server 3201 --directory build/render-ab --bind 127.0.0.1
```
