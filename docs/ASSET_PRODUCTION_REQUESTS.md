# Asset production requests - Vector Valley

Dokumen ini adalah spesifikasi aset visual yang diminta dari tim artwork
(ChatGPT). Hermes tidak lagi memproduksi artwork pengganti sendiri: tugasnya
adalah post-processing, validasi teknis, konfigurasi resource Godot, komposisi
scene, implementasi animasi, lighting/shader, testing, dan kompatibilitas
WebAssembly. Semua artwork kanonik yang masuk harus mengikuti spesifikasi di
sini dan tetap bisa diedit lewat scene/resource Godot native.

Referensi warna dan gaya: `ART_STYLE.md` (repo) dan
`assets/source/vector_valley_pack/docs/ART_STYLE_GUIDE.md`.
Paket referensi gambar ikut di `VECTOR_VALLEY_ASSET_PRODUCTION_REQUEST.zip`.

## 1. Kontrak teknis global

| Aturan | Nilai |
| --- | --- |
| Grid dunia | 16x16 px logis, integer scaling, filter NEAREST |
| Viewport dunia | 240x160 logis |
| Terrain | tile 32x32, ditampilkan pada skala 0.5 (16 px logis) |
| Aktor field | cell 96x96, kaki di (48,88) |
| Sprite battle | cell 128x128, kaki di (64,120) |
| Portrait | 512x640 |
| Menu illustration | 1024x1024 |
| Ikon UI | 48x48 (opsional 96x96 @2x) |
| Battle background | 480x320 per layer |
| VFX | frame 64x64, strip horizontal |
| Format | PNG RGBA, tanpa anti-aliasing, hard pixel |
| Naming | `snake_case`: `<category>_<subject>_<variant>.png` |
| Larangan | jangan bake teks/UI ke artwork, jangan bake shadow ke prop |

Setiap sheet animasi menyertakan metadata JSON (`frame_w`, `frame_h`,
`columns`, `rows`, `row_order`, `fps`, `loop`, `anchor`).

## 2. Prioritas

- **P0** - dibutuhkan agar Kampung Vektor terlihat produksi (karakter field,
  terrain kampung, prop dasar, portrait dialog).
- **P1** - presentasi battle dan UI Vector Flow.
- **P2** - ekspansi hutan, dungeon, interior, landmark, VFX tambahan.

## 3. Karakter party (Vektor, Lina, Bram, Sari)

Karakter kanonik: `assets/world/actors/pack/<nama>.png` (4x4 cell 96x96,
baris down/left/right/up, kolom 0 diam, 1-3 jalan). Desain warna: lihat
`ART_STYLE.md` bagian 2.2 dan audit paket. Jangan mendesain ulang karakter:
pertahankan rambut, pakaian, dan palet dari atlas kanonik.

Common spec untuk semua baris tabel di bawah: kategori `character_field`,
resolusi 96x96/frame, pivot kaki (48,88), RGBA transparan, perspektif top-down
3/4 dengan empat arah, format PNG sheet + JSON, integrasi ke
`resources/characters/pack_<nama>_frames.tres` (animasi editable di
SpriteFrames).

| Asset ID | Priority | Animasi | Frame | Arah | Timing | Tujuan game | Batasan sekarang |
| --- | --- | --- | --- | --- | --- | --- | --- |
| chr_vektor_idle_breath | P0 | idle bernapas | 2 | 4 | 4 fps loop | diam di field, tubuh bergerak halus (bukan hanya cape) | hanya pose diam statis |
| chr_vektor_walk | P0 | walk | 4 | 4 | 7 fps loop | berjalan | frame kandidat, belum motion-tested |
| chr_vektor_run | P1 | run | 4 | 4 | 11 fps loop | sprint (Shift) | belum ada |
| chr_vektor_interact | P1 | interact | 2 | 1 (down) | 6 fps sekali | menekan E di depan objek | belum ada |
| chr_vektor_battle_idle | P1 | battle idle | 2 | 1 (3/4 menghadap kanan) | 4 fps loop | menunggu giliran | memakai pose field |
| chr_vektor_attack | P1 | attack | 4 | 1 | 10 fps sekali | serangan dasar | animasi transform dari pose tunggal |
| chr_vektor_cast | P1 | skill cast | 4 | 1 | 8 fps sekali | memakai skill |
| chr_vektor_guard | P1 | guard | 2 | 1 | 6 fps loop | bertahan |
| chr_vektor_hit | P1 | hit reaction | 2 | 1 | 8 fps sekali | menerima damage |
| chr_vektor_victory | P1 | victory | 4 | 1 | 8 fps sekali | menang battle |
| chr_vektor_defeat | P1 | defeat | 4 | 1 | 6 fps sekali | kalah/0 HP |
| chr_vektor_portrait_neutral | P0 | portrait | 1 | - | - | dialog, menu party | SVG lama, belum ada PNG portrait final |
| chr_vektor_expr_* | P1 | senang, sedih, marah, kaget | 4 | - | - | ekspresi dialog | belum ada |
| chr_vektor_menu_illustration | P2 | full-body illustration | 1 | - | - | menu Vector Flow | belum ada |

Empat baris animasi pertama diulang untuk Lina, Bram, Sari dengan ID
`chr_<nama>_<animasi>`; frame count dan timing sama. Perbedaan tinggi tubuh
(71/71/78/69 px) dipertahankan, kaki tetap di (48,88).

Portrait per karakter: 512x640 RGBA, bust shot, latar transparan, gaya
painterly anime konsisten satu sama lain. Referensi wajah: atlas kanonik.

## 4. Enemy dan boss

Kategori `enemy_field` / `enemy_battle`. Prioritas P1.

| Asset ID | Priority | Ukuran | Frame | Tujuan | Integrasi |
| --- | --- | --- | --- | --- | --- |
| ene_slime_idle | P1 | 96x96 | 4 idle loop 6 fps | musuh dasar | `resources/characters/enemy_frames.tres` (kind_0) |
| ene_bat_idle | P1 | 96x96 | 4 | musuh terbang | kind_1 |
| ene_golem_idle | P1 | 128x128 | 4 | musuh berat | kind_2 |
| ene_shade_idle | P1 | 96x96 | 4 | musuh gelap | kind_3 |
| ene_slime_battle | P1 | 128x128 | 1 + hurt 2 | sprite battle | `scenes/battle/ActorSlot.tscn` |
| boss_kristal_idle | P1 | 192x192 | 6 loop 5 fps | boss kristal | battle boss |
| boss_kristal_attack | P1 | 192x192 | 6 | boss attack | battle boss |

Semua: RGBA, kaki di dasar, menghadap kiri (di-flip untuk kanan), tanpa
background.

## 5. Environment

### 5.1 Terrain kampung (P0)

Kategori `terrain`. Tile 32x32 seamless, ditampilkan 0.5.

| Asset ID | Priority | Isi | Keterangan |
| --- | --- | --- | --- |
| ter_kampung_grass_blob | P0 | 16 tile autotile rumput vs tanah | blob 47-tile ideal; minimal edge N/S/E/W + 4 corner luar |
| ter_kampung_dirt | P0 | 4 varian fill tanah + edge | saat ini sampler, banyak sudut hilang |
| ter_kampung_water_shore | P0 | shore + sudut air/pasir 4 arah | pond sekarang memakai tile shore yang tidak lengkap |
| ter_kampung_stone_path | P0 | cobblestone + edge | untuk alun-alun |
| ter_kampung_cliff | P1 | cliff face + top | belum ada di paket |
| ter_kampung_decor | P0 | bunga, batu, rumput liar, semak, tunggul | decal di atas grass |

### 5.2 Prop kampung (P0/P1)

Kategori `prop_village`. PNG RGBA, kontak tanah di bawah-tengah, tanpa shadow
terbakar, gaya 3/4 konsisten. Yang sudah ada: house_red, house_thatch,
tree_green, tree_pink, well, market_stall, fence, bridge_wood, lamp_post,
signpost, chest_red, crate, barrel, flower_bush.

Diminta tambahan: `shop_blue` (P0), `inn` (P0), `house_small` (P0),
`tree_oak_large` (P0), `tree_autumn` (P1), `bush_round` (P0), `rock_large`
(P1), `rock_small` (P0), `bench` (P1), `flowerbed` (P1), `laundry_line` (P2),
`cart` (P1), `haystack` (P2), `garden_plot` (P1), `well_second` (P2),
`fence_gate` (P1), `lamp_blue` (P1), `banner_pole` (P2),
`interior_floor_wood` (P1), `interior_wall` (P1), `table` (P1), `chair`
(P1), `bed` (P1), `bookshelf` (P1), `rug` (P2), `candle` (P2), `pot` (P2).

Ukuran: lebar 16-160 px, tinggi 16-160 px sesuai prop; konsisten dengan tinggi
karakter 38-43 px di dunia (pintu rumah sekitar 1.5x tinggi karakter).

### 5.3 Hutan, dungeon, interior (P1/P2)

| Asset ID | Priority | Isi |
| --- | --- | --- |
| ter_forest_set | P1 | grass/dirt/water hutan, moss, akar, jamur |
| prop_forest_set | P1 | 3 jenis pohon hutan, pakis, batu, kayu tumbang, sungai kecil |
| ter_dungeon_set | P2 | lantai, dinding, pilar, pintu, reruntuhan, kristal |
| prop_dungeon_set | P2 | pilar rusak, obor, peti, puzzle plate, crystal cluster |
| ter_interior_set | P2 | lantai kayu/ubin, dinding, tangga |

## 6. UI Vector Flow

Kategori `ui`. Ikon 48x48 RGBA transparan (bukan crop dengan latar gelap),
gaya garis neon + aksen emas seperti theme sekarang.

| Asset ID | Priority | Isi | Jumlah |
| --- | --- | --- | --- |
| ui_icon_item | P0 | potion, crystal, weapon, armor, ring, staff, dll | 33 |
| ui_icon_skill | P1 | ikon skill elemental + matematika | 12 |
| ui_icon_status | P1 | guard, boost, break, poison, dll | 8 |
| ui_gauge_frames | P1 | frame HP/AP gauge (9-slice) | 4 |
| ui_button_prompt | P0 | tombol A/B/Menu/Spasi/Mouse | 8 |
| ui_menu_decoration | P1 | ornamen geometris, background panel, transisi | 8 |
| ui_notification | P2 | toast, ikon quest selesai | 4 |

Teks, angka, dan tombol tetap Control node Godot; yang diminta hanya artwork
di belakangnya.

## 7. Battle presentation (P1)

| Asset ID | Priority | Ukuran | Layer |
| --- | --- | --- | --- |
| bg_battle_hutan | P1 | 480x320 | 3 (sky/far, mid, near) |
| bg_battle_gua | P1 | 480x320 | 3 |
| bg_battle_kampung | P1 | 480x320 | 3 |
| bg_battle_lake | P2 | 480x320 | 3 |
| vfx_crystal_slash | P1 | 8 frame 64x64 | - |
| vfx_vector_math | P1 | 8 frame 64x64 | panah/koordinat |
| vfx_elemental_fire/ice/wind/thunder | P1 | 8 frame masing-masing | - |
| vfx_healing | P1 | 8 frame | - |
| vfx_shield | P1 | 6 frame | - |
| vfx_impact | P1 | 6 frame | - |
| ui_victory_banner | P2 | 480x160 | - |

VFX: RGBA, latar transparan, additive-friendly (jangan hitam pekat), tidak
menutupi angka damage.

## 8. Referensi kanonik dan integrasi

- Karakter: `assets/world/actors/pack/<nama>.png`, preview walk di
  `evidence/asset_phase2/character_previews/`.
- Portrait yang sudah diterima: `assets/source/generated/portraits/`
  (Vektor, Lina, Bram). Sari pending.
- Terrain dan prop: `assets/world/terrain/pack/`,
  `assets/world/props/kampung/`.
- Kampung playable: screenshot di paket request.
- Integrasi: setiap aset diterima akan diproses lewat `tools/vector_valley_pack.py`,
  didaftarkan di `docs/ASSET_MANIFEST.md`, lalu dijadikan resource Godot
  editable (SpriteFrames/TileSet/PackedScene) dan divalidasi di
  `KampungBenchmark.tscn` sebelum masuk map utama.

## 9. Status permintaan (update 11 Desember 2026, Vol.2 P0 Batch A)

| Asset ID | Status | Catatan |
| --- | --- | --- |
| chr_*_idle_breath | delivered + integrated | 2 frame 4 fps, kaki tetap; motion test lolos, dipakai produksi |
| chr_*_walk | not upgraded | Paket hanya repackaging walk lama |
| ter_kampung_grass_blob | delivered, benchmark-validated | TileSet editable + KampungBenchmarkV2 |
| ter_kampung_water_shore | delivered, benchmark-validated | Collision air aktif |
| ter_kampung_stone_path | delivered, benchmark-validated | Plaza batu |
| ter_kampung_dirt | delivered, benchmark-validated | 4 fill |
| ter_kampung_fills | delivered, ready | Belum dipakai di scene |
| chr_*_run/interact/battle/cast/guard/hit/victory/defeat | pending | Belum ada artwork |
| chr_*_portrait/expr/menu_illustration | partial | Vektor/Lina/Bram accepted; Sari Revision 2: card_96 integrated, neutral accepted (belum ada slot besar) |
| ene_*/boss_* | pending | Belum ada artwork |
| ter_forest_set, ter_dungeon_set, ter_interior_set | pending | Belum ada artwork |
| ui_icon_item/skill/status, gauge, prompt, decoration | partial (Batch D) | 33 ikon + 8 prompt transparan delivered; item:tonik terintegrasi di UI, sisanya staged; prompt a/b/mouse tidak dipakai (tidak ada binding) |
| prop_village (Batch C) | partial | 12 prop delivered, 57 instance terintegrasi di Kampung; flower/fern masih pending revisi 1x |
| bg_battle_*, vfx_* | pending | Belum ada artwork |

Catatan: batch ini tidak menyelesaikan P0 secara keseluruhan; portrait Sari,
prop/vegetasi tambahan, decal, ikon transparan dan button prompt tetap pending.

## 10. Catatan revisi untuk ChatGPT (Sari portrait, Batch B)

Kandidat `chr_sari_portrait_neutral.png` (512x640 RGBA, alpha bersih, sudut
transparan) sudah diuji di UI nyata (halaman Regu Vector Flow, kartu detail
96x96). Hasil:

- Ditolak untuk UI saat ini. Gaya painterly anime tidak menyatu dengan UI
  pixel-art; pada 96x96 detail wajah/rambut/trim menjadi mud dan kurang
  terbaca dibanding SVG yang ada.
- Ketidakcocokan desain: kostum didominasi cape navy, sedangkan sprite
  kanonik Sari memakai dress krem/putih dengan trim emas. Emblem infinity dan
  beret krem dengan band navy/emas sudah sesuai dan terbaca.
- Framing alternatif `halfbody_alt` belum dipakai; UI hanya butuh bust
  yang bersih pada ukuran kecil.
- Saran: kalau portrait painterly tetap diinginkan, kirim versi yang
  disederhanakan untuk 96x96 (palette lebih sedikit, edge keras, siluet jelas)
  atau portrait pixel-art yang konsisten dengan Vektor/Lina/Bram. Kalau untuk
  kartu besar, kirim resolusi penuh dengan latar terpisah.
- File kandidat dipertahankan di `assets/source/vector_valley_pack_vol2_batchb/`.

### Update Revision 2 (diterima)

`Vector_Valley_Vol2_BatchB_Sari_Revision2`:
- `chr_sari_portrait_card_96.png` (96x96, binary alpha) - ACCEPT. Diuji di
  kartu detail Regu yang sebenarnya pada ukuran native 96x96: lebih terbaca
  dan lebih cocok dengan UI pixel dibanding SVG lama. Sudah dipasang sebagai
  `assets/ui/portraits/sari.png`; SVG lama dipensiunkan ke
  `assets/source/vector_valley_pack_vol2_batchb_rev2/superseded/` (tidak
  dihapus).
- `chr_sari_portrait_neutral.png` (512x640, binary alpha) - ACCEPT sebagai
  artwork, belum di-wire: UI saat ini tidak punya slot portrait lebih besar
  dari 96px (dialog tidak menampilkan portrait).
- Catatan sisa: detail sangat halus (rantai beret, lace collar) bisa menjadi
  noise 1px pada ukuran kecil; framing bust sudah benar.
