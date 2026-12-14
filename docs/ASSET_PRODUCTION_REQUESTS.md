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

### 3.1 Overlay perlengkapan visual (M3.9, P0)

Hasil investigasi M3.9: perlengkapan di Vector Valley saat ini hanya berupa
stat - `equipment:0` Tanpa perlengkapan, `equipment:1` Lencana Daya (+4 ATK),
`equipment:2` Jubah Pelindung (+4 DEF). Tidak ada artwork perlengkapan yang
menempel pada karakter dan tidak ada sistem attachment. Battle idle memakai
`resources/characters/party_<nama>_battle_frames.tres` (cell 128x128, kaki di
(64,120), `anchor_margin` 8) yang tidak memuat senjata atau aksesori. Frame
eksplorasi (`pack_<nama>_frames.tres`) adalah resource terpisah dan tidak
dipakai di battle. Karena aset kanonik belum ada, tidak ada placeholder yang
dipasang dan nama perlengkapan ditampilkan di panel status battle.

Common spec: cell 128x128 px, RGBA transparan, filter NEAREST, kaki (64,120),
menghadap 3/4 ke kanan, satu sheet overlay per karakter per perlengkapan,
nama animasi sama dengan resource dasar, plus metadata JSON (`attachment`,
`frame_w`, `frame_h`, `anchor`, `z`, `states`). Overlay digambar di atas body;
untuk jubah boleh `z=-1` (di belakang body).

| Asset ID | Karakter | Tampilan perlengkapan | State animasi | Referensi sprite sekarang | Frame | Jumlah frame | Arah | Ground anchor | Target resource |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| eq_vektor_badge | Vektor | Lencana Daya emas kecil di dada/kiri atas | battle_idle, guard, hit, cast, victory, defeat | `assets/world/actors/vol4a/chr_vektor_battle_idle.png` | 128x128 | 2/2/2/4/4/4 | 3/4 kanan | (64,120) | `resources/characters/equipment_vektor_daya.tres` |
| eq_lina_badge | Lina | Lencana Daya emas di kerah | battle_idle, guard, hit, cast, victory, defeat | `assets/world/actors/vol4a/chr_lina_battle_idle.png` | 128x128 | 2/2/2/4/4/4 | 3/4 kanan | (64,120) | `resources/characters/equipment_lina_daya.tres` |
| eq_bram_badge | Bram | Lencana Daya pada sabuk/dada berbulu | battle_idle, guard, hit, cast, victory, attack | `assets/world/actors/vol4a/chr_bram_battle_idle.png` | 128x128 | 2/2/2/4/4/4 | 3/4 kanan | (64,120) | `resources/characters/equipment_bram_daya.tres` |
| eq_sari_badge | Sari | Lencana Daya pada bros topi/dada | battle_idle, guard, hit, victory, defeat, attack | `assets/world/actors/vol4a/chr_sari_battle_idle.png` | 128x128 | 2/2/2/4/4/4 | 3/4 kanan | (64,120) | `resources/characters/equipment_sari_daya.tres` |
| eq_vektor_cloak | Vektor | Jubah Pelindung biru-gelap bertepi emas | battle_idle, guard, hit, cast, victory, defeat | `assets/world/actors/vol4a/chr_vektor_battle_idle.png` | 128x128 | 2/2/2/4/4/4 | 3/4 kanan | (64,120) | `resources/characters/equipment_vektor_jubah.tres` |
| eq_lina_cloak | Lina | Jubah Pelindung di atas mantel hijau | battle_idle, guard, hit, cast, victory, defeat | `assets/world/actors/vol4a/chr_lina_battle_idle.png` | 128x128 | 2/2/2/4/4/4 | 3/4 kanan | (64,120) | `resources/characters/equipment_lina_jubah.tres` |
| eq_bram_cloak | Bram | Jubah Pelindung lebar menutup mantel bulu | battle_idle, guard, hit, cast, victory, attack | `assets/world/actors/vol4a/chr_bram_battle_idle.png` | 128x128 | 2/2/2/4/4/4 | 3/4 kanan | (64,120) | `resources/characters/equipment_bram_jubah.tres` |
| eq_sari_cloak | Sari | Jubah Pelindung pendek di atas rok | battle_idle, guard, hit, victory, defeat, attack | `assets/world/actors/vol4a/chr_sari_battle_idle.png` | 128x128 | 2/2/2/4/4/4 | 3/4 kanan | (64,120) | `resources/characters/equipment_sari_jubah.tres` |

Overlay wajib sinkron 1:1 dengan animasi dasar. Jumlah frame dasar yang terverifikasi:

| Karakter | battle_idle | attack | cast | guard | hit | victory | defeat |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Vektor | 2 | - (ditolak) | 4 | 2 | 2 | 4 | 4 |
| Lina | 2 | - (ditolak) | 4 | 2 | 2 | 4 | 4 |
| Bram | 2 | 4 | 4 | 2 | 2 | 4 | - (ditolak) |
| Sari | 2 | 4 | - (ditolak) | 2 | 2 | 4 | 4 |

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
| chr_*_run/interact/battle/cast/guard/hit/victory/defeat | partial (Vol.4A) | Battle idle/guard/hit/victory/defeat diterima; attack ditolak untuk Vektor/Lina, cast ditolak untuk Sari, defeat Bram ditolak; walk/run belum ada |
| chr_*_portrait/expr/menu_illustration | partial | Vektor/Lina/Bram accepted; Sari Revision 2: card_96 integrated, neutral accepted (belum ada slot besar); Vol.6: 4 ilustrasi menu 1024x1024 diterima dan dipakai prototipe halaman Regu, varian alt Vektor ditolak |
| ene_*/boss_* | partial (Vol.3) | 4 enemy idle + boss idle/attack + slime battle diterima; idle lapangan terintegrasi, sisanya staged |
| ter_forest_set, ter_dungeon_set, ter_interior_set | partial (Vol.3) | 4 atlas transisi 47-mask + fill atlas diterima sebagai material tanah parsial; benchmark terisolasi dibuat, belum dipakai di region |
| ui_icon_item/skill/status, gauge, prompt, decoration | partial (Batch D) | 33 ikon + 8 prompt transparan delivered; item:tonik terintegrasi di UI, sisanya staged; prompt a/b/mouse tidak dipakai (tidak ada binding) |
| prop_village (Batch C) | revised | 12 prop delivered, 29 instance terintegrasi di Kampung; revisi flower/fern 1x dari Vol.3 diterima dan terpasang |
| bg_battle_*, vfx_* | partial (Vol.3+Vol.5) | 9 strip VFX diterima; 4 dipetakan ke SkillKind battle, elemen lain staged. Background 3 layer Vol.5 terintegrasi untuk Kampung/Hutan/Danau/Gua; region 4-7 belum ada art |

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

## 11. Spesifikasi produksi terkini (update stabilisasi, Desember 2026)

Bagian ini merangkum permintaan yang masih terbuka dengan angka pasti. Referensi
kanonik:
- Sprite field: `assets/world/actors/pack/<nama>.png` (atlas 4x4, sel 96x96,
  baris down/left/right/up, kaki di (48,88); tinggi tubuh 71/71/78/69 px).
- Portrait diterima: `assets/source/generated/portraits/` (Vektor, Lina, Bram)
  dan `assets/source/vector_valley_pack_vol2_batchb_rev2/` (Sari).
- Terrain/prop runtime: `assets/world/terrain/pack/`,
  `assets/world/props/kampung/`, `scenes/world/props/environment/`.
- Gaya: `ART_STYLE.md` dan
  `assets/source/vector_valley_pack/docs/ART_STYLE_GUIDE.md`.

Aturan teknis yang berlaku untuk semua item: PNG RGBA, binary alpha, tanpa
anti-aliasing, hard pixel, tanpa teks/UI/shadow yang dibakar, anchor di
bawah-tengah (kecuali disebut lain), metadata JSON untuk setiap sheet
(`frame_w`, `frame_h`, `columns`, `rows`, `row_order`, `fps`, `loop`, `anchor`).

### 11.1 Revisi flower dan fern (prioritas kecil, P0 sisa)

| Asset | Ukuran sekarang | Masalah | Target |
| --- | --- | --- | --- |
| flower_white | 32x29 | siluet tipis, hampir hilang di 1x | rumpun lebih padat, batang >= 2 px, kelopak kontras |
| flower_pink | 32x30 | idem | idem |
| fern | 32x21 | paling lemah | daun lebih lebar, minimal 3 frond |

Kriteria terima: terbaca di atas rumput dan tanah pada skala 1x (dibandingkan
dengan contact sheet Batch C), tanpa tepi kotak.

### 11.2 Animasi jalan dan lari (field)

| Animasi | Frame | Arah | FPS | Catatan |
| --- | --- | --- | --- | --- |
| walk | 4 | 4 | 7 loop | paket walk lama belum di-upgrade |
| run | 4 | 4 | 11 loop | lereng tubuh 3-5 derajat, tidak menambah frame |

Sel 96x96, kaki tetap (48,88), tinggi tubuh dipertahankan per karakter.

### 11.3 Animasi battle karakter

Sel 128x128, kaki (64,120), 3/4 menghadap kanan, gaya sama dengan field.

| Animasi | Frame | FPS | Loop |
| --- | --- | --- | --- |
| battle idle | 2 | 4 | ya |
| attack | 4 | 10 | sekali |
| cast | 4 | 8 | sekali |
| guard | 2 | 6 | ya |
| hit | 2 | 8 | sekali |
| victory | 4 | 8 | sekali |
| defeat | 4 | 6 | sekali |

### 11.4 Enemy dan boss

| Asset | Ukuran | Frame | FPS | Catatan |
| --- | --- | --- | --- | --- |
| ene_slime_idle | 96x96 | 4 | 6 loop | musuh dasar |
| ene_bat_idle | 96x96 | 4 | 8 loop | terbang |
| ene_golem_idle | 128x128 | 4 | 5 loop | musuh berat |
| ene_shade_idle | 96x96 | 4 | 6 loop | musuh gelap |
| boss_kristal_idle | 192x192 | 6 | 5 loop | boss kristal |
| boss_kristal_attack | 192x192 | 6 | 10 sekali | serangan boss |

Menghadap kiri (di-flip untuk kanan), kaki di dasar frame, tanpa background.

### 11.5 Tileset hutan, dungeon, interior

Tile 32x32 seamless, ditampilkan pada skala 0.5 (16 px logis), dipisah per
layer ground/detail/object. Minimum per set: 16 tile edge + 4 corner luar
(blob 47 ideal).

| Set | Wajib ada |
| --- | --- |
| Hutan | rumput gelap, tanah, air sungai, moss, akar, jamur, tepi bayangan pohon |
| Dungeon | lantai batu, dinding, pilar, pintu, reruntuhan, kristal, tangga |
| Interior | lantai kayu/ubin, dinding, tangga, karpet, jendela |

### 11.6 VFX spritesheet

Frame 64x64 horizontal strip, RGBA, additive-friendly (jangan latar hitam
pekat), anchor tengah (32,32), 6-8 frame. Yang diminta: crystal_slash,
vector_math, fire, ice, wind, thunder, healing, shield, impact.

### 11.7 Battle background

480x320 per layer, 3 layer (sky/far, mid, near) untuk parallax; tanpa karakter
atau teks. Wilayah: hutan, gua, kampung, danau.

### 11.8 Artwork menu Vector Flow

Ilustrasi 1024x1024 per karakter, latar transparan, bust atau full-body 3/4,
tanpa teks/UI, margin aman 64 px. Dipakai di panel kanan hub; portrait besar
Sari 512x640 sudah diterima dan menunggu slot UI yang sesuai.

Cara kirim: satu folder per batch berisi PNG + metadata JSON + README singkat
yang menyebut asset ID dari dokumen ini.
## Landscape battle background reconstruction

Priority requests for ChatGPT artwork review. Reference package:
`Vector_Valley_Battle_Background_Artwork_Request.zip`. Approved existing
regional art remains in use while these plates are outstanding.

| Region | Brief | Design horizon and clear feet band | Target runtime path |
| --- | --- | --- | --- |
| Kampung Vektor | Village square with canonical timber houses, windmill and stone path. Keep roofs and duplicated building silhouettes out of the dueling lane. Warm upper-left daylight. | Horizon 0.58–0.63; continuous stone/dirt ground at y=0.73–0.91. | `assets/battle/vol5/kampung/landscape_plate.png` |
| Danau Titik | Dry embankment at the lake, with the dock and water behind the actors. Keep the bank readable all the way across the combat lane. Cool upper-left daylight with subdued reflected water highlights. | Horizon 0.50–0.57; uninterrupted dry bank at y=0.74–0.91. | `assets/battle/vol5/lake/landscape_plate.png` |

Deliver 1920×1080 RGBA PNG, 16:9, with an opaque, complete landscape plate.
Use a shallow elevated three-quarter view and consistent pixel clusters at
the sprite scale. Keep the unobstructed party footprint within x=0.10–0.46
and reserve x=0.63–0.84 for a boss with visible feet. Keep foreground props
near the corners, above-ground labels absent, and the upper-left command
area readable. Coordinates are normalized to the full image.

An optional true layered delivery may include independently painted,
same-size far scenery, transparent midground, continuous ground, and
transparent foreground. Supply both a perfectly aligned composite and at
least 5% painted overscan behind moving layers. Do not split, mirror, or
stretch rows from the plate. Keep the source pack intact; stage approved
runtime copies and bind `landscape_plate` in the regional preset, then
review grounding and camera recovery at all landscape target resolutions.

## 12. Audio M6 dan prop lingkungan (Desember 2026)

Ambience per region sudah memakai loop prosedural original dari
`assets/audio/generate_audio.py` (village, forest, lake, cave, ruins, tower,
market, harbor). Langkah kaki per permukaan saat ini memakai satu sampel
`sfx_footstep.wav` dengan pitch, volume dan irama berbeda per permukaan -
belum ada sampel terpisah yang disetujui. Semua entri di bawah adalah
permintaan baru; tidak ada yang boleh dianggap selesai sebelum file asli
disetujui dan didaftarkan di `AudioDirector`.

| Nama suara | Event gameplay | Durasi | Loop | Format | Kategori volume | Target path |
| --- | --- | --- | --- | --- | --- | --- |
| `footstep_grass` | langkah di rumput (tile 0, 4) | 0.10-0.15 s | tidak | WAV mono 16-bit | SFX | `assets/audio/sfx_footstep_grass.wav` |
| `footstep_dirt` | langkah di jalan tanah (tile 5) | 0.10-0.15 s | tidak | WAV mono 16-bit | SFX | `assets/audio/sfx_footstep_dirt.wav` |
| `footstep_stone` | langkah di batu/reruntuhan (tile 8) | 0.12-0.18 s | tidak | WAV mono 16-bit | SFX | `assets/audio/sfx_footstep_stone.wav` |
| `footstep_wood` | langkah di papan/dermaga (tile 9, 10) | 0.10-0.16 s | tidak | WAV mono 16-bit | SFX | `assets/audio/sfx_footstep_wood.wav` |
| `footstep_sand` | langkah di pasir (tile 11) | 0.12-0.18 s | tidak | WAV mono 16-bit | SFX | `assets/audio/sfx_footstep_sand.wav` |
| `footstep_ice` | langkah di es (tile 2) | 0.08-0.14 s | tidak | WAV mono 16-bit | SFX | `assets/audio/sfx_footstep_ice.wav` |
| `bgm_field_<region>` | loop field per region (opsional, 8 region) | 16-32 s | ya | WAV/OGG loop-ready | Music | `assets/audio/bgm_field_<region>.wav` |
| `sfx_puzzle_correct` | jawaban benar / teka-teki selesai | 1.0-2.0 s | tidak | WAV mono 16-bit | SFX | `assets/audio/sfx_puzzle_correct.wav` |
| `sfx_puzzle_wrong` | jawaban salah | 0.5-1.0 s | tidak | WAV mono 16-bit | SFX | `assets/audio/sfx_puzzle_wrong.wav` |
| `sfx_quest_update` | petunjuk baru / progres quest | 0.8-1.5 s | tidak | WAV mono 16-bit | SFX | `assets/audio/sfx_quest_update.wav` |
| `sfx_menu_move` | pindah pilihan | 0.04-0.08 s | tidak | WAV mono 16-bit | SFX | `assets/audio/sfx_menu_move.wav` |
| `sfx_menu_confirm` | konfirmasi | 0.06-0.12 s | tidak | WAV mono 16-bit | SFX | `assets/audio/sfx_menu_confirm.wav` |
| `sfx_menu_cancel` | batal / kembali | 0.06-0.12 s | tidak | WAV mono 16-bit | SFX | `assets/audio/sfx_menu_cancel.wav` |
| `sfx_portal` | masuk portal | 0.5-1.0 s | tidak | WAV mono 16-bit | SFX | `assets/audio/sfx_portal.wav` |

Prop lingkungan: sumber asap cerobong belum bisa dipasang karena map utama
belum memiliki rumah ber-cerobong (prop `house_red`/`house_thatch` hanya ada
di benchmark). Dibutuhkan prop rumah dengan marker cerobong di
`scenes/world/props/kampung/` agar `smoke_points` RegionEnvironment bisa
diisi dari data, bukan koordinat tebakan.

## 13. Armed battle animation (M7.3.2, Desember 2026)

Paket `Vector_Valley_M7_Armed_Battle_Candidates.zip` (Rev3) menambahkan senjata
sebagai identitas kelas: Vektor pedang, Lina busur, Bram perisai + gauntlet,
Sari tongkat kristal. Ini presentasi visual, bukan item equipment: tidak ada
stat, equipment ID, atau aturan combat yang berubah. Kandidat Rev3 dipreview
lewat `--m7-preview` (QA-only) dan belum dipromosikan.

Spesifikasi dasar tetap: sel 128x128, RGBA binary alpha, kaki (64,120)
(`anchor_margin` 8), 3/4 menghadap kanan, tanpa efek sihir yang dibakar ke
sprite.

### 13.1 Perbaikan strip Rev3

| Asset | Masalah terukur | Permintaan |
| --- | --- | --- |
| semua 8 strip Rev3 | baris opaque terbawah y=120; resource resmi berjangkar pada y=119 (margin 8) | ekspor ulang digeser 1 px ke atas agar baseline sama dengan animasi resmi |
| chr_vektor_attack frame 2 | pusat kaki ~x=57.5-60.2, strip lain ~64 | re-center frame ke x≈64 tanpa memotong pedang di tepi sel |
| chr_lina_attack | bentuk busur, string dan arrow berubah/hilang antar frame | satu siluet busur, titik string dan nock arrow yang konsisten di 4 frame |
| chr_sari_battle_idle | kostum/rambut/mata berbeda dari desain resmi (color blocking terbalik) | kembalikan ke desain resmi, atau ajukan redesign eksplisit untuk disetujui |
| chr_bram_battle_idle | rambut dan cape bergeser dari desain resmi | selaraskan rambut/cape; massa tubuh dan perisai sudah baik |

### 13.2 State yang belum punya versi armed (senjata hilang saat transisi)

Semua state di bawah masih memakai artwork lama tanpa senjata. Saat battle
berpindah ke state ini, senjata menghilang lalu muncul lagi ketika kembali ke
armed idle. Semua diminta P1 dengan sel, anchor, arah dan gaya yang sama.

| Karakter | State yang diminta | Frame | FPS | Loop |
| --- | --- | --- | --- | --- |
| Vektor | cast, defeat, guard, hit, victory | 4/4/2/2/4 | 8/6/6/8/8 | tidak/pegang/tidak/tidak/tidak |
| Lina | cast, defeat, guard, hit, victory | 4/4/2/2/4 | 8/6/6/8/8 | tidak/pegang/tidak/tidak/tidak |
| Bram | attack, cast, guard, hit, victory | 4/4/2/2/4 | 10/8/6/8/8 | tidak/tidak/tidak/tidak/tidak |
| Sari | attack, defeat, guard, hit, victory | 4/4/2/2/4 | 10/6/6/8/8 | tidak/pegang/tidak/tidak/tidak |

`defeat` dipegang pada frame terakhir (tidak kembali ke idle). Jumlah frame
harus sama dengan resource dasar agar `BattleEquipmentVisual` dan
`frames_finished` tetap sinkron. Overlay equipment (bagian 3.1) tetap ditunda
sampai set armed ini disetujui.

### 13.3 Kriteria terima

- Tinggi dan proporsi armed idle sama dengan idle resmi per karakter.
- Senjata yang sama (bentuk, panjang, warna) di semua frame dan semua state.
- Kaki menempel baseline yang sama dengan animasi resmi.
- Tidak ada senjata yang menembus anggota party lain pada formasi 2x2.
- Transisi armed idle -> state lain -> armed idle tidak menghilangkan senjata.

### 13.4 Update M7.3.4 (Vol.4B-4E complete armed candidates)

Paket `Vector_Valley_M7_Complete_Armed_Candidates.zip` mengirim 28 strip / 88
slot untuk 7 state x 4 karakter dengan baseline opaque y=119. Empat strip yang
sudah diterima (Vektor/Lina/Bram battle_idle, Bram defeat) dipertahankan
byte-for-byte. Integrasi preview Rev4 mencakup semua state, jadi tidak ada lagi
state yang kembali ke artwork tanpa senjata. Sisa permintaan:

| Asset | Temuan terukur | Permintaan |
| --- | --- | --- |
| chr_vektor_attack frame 2 | pusat kaki x=52.7 (frame lain 65.3-65.6) | re-center ke x~64 |
| chr_vektor (hit, victory, defeat) | fringe putih pada tepi rambut/cape/boot | matte ulang, hilangkan sisa warna terang |
| chr_vektor sword (semua state) | panjang/lebar/hilt berubah antar state | satu geometri pedang kanonik |
| chr_lina (attack, hit, defeat) | string/arrow tidak terbaca; defeat terlihat seperti idle | string dan nock konsisten; pose defeat jelas |
| chr_bram shield (attack, cast, hit, victory) | emblem dan rim berubah tergantung sudut | emblem perisai kanonik yang sama di semua state |
| chr_bram victory | tinggi 114 vs idle 108, massa berkurang | kembalikan massa tubuh idle |
| chr_sari (attack, hit) | sequence memakai slot lain (provisional) | frame orisinal 4/2 frame |
| chr_sari battle_idle | proporsi tubuh sedikit berbeda dari idle resmi | selaraskan proporsi |

Verdict per state ada di `Vector_Valley_M7_3_4_Complete_Armed_Review.zip`.
## M8 regional environment follow-up

Use `Vector_Valley_M8_Environment_Artwork_Request.zip` for canonical art and
in-world references. `requests.json` gives the exact delivery names, sizes,
anchors and intended uses. Essential requests are a frozen shore kit for
Danau, integrated rock boundary tiles for Gua, and material transitions for
Reruntuhan, Menara, Pasar and Pelabuhan. Existing shallow palette ramps,
16 px gameplay grid, fixed paths, and top-left lighting remain the reference.

The other essential work is a native-resolution Danau battle plate and
dedicated backgrounds for Reruntuhan, Menara, Pasar and Pelabuhan. Hutan and
Gua use coherent existing biome cells. Dedicated replacements for them are
optional. The current Kampung plate is kept as the framing reference.

Use the existing wells, fences, crates, barrels, ruin arches, forest props
and crystal clusters as-is. Optional new props should add a distinct regional
silhouette such as a mooring cleat, folded market goods or a low survey plinth.
No character, prop already in the catalogue, or collision geometry needs a
replacement for the first composition pass.

### Status M8 battle plates Rev1 (2026-12-14)

`Vector_Valley_M8_Battle_Backgrounds_Rev1.zip` delivered the five essential
plates (Danau, Reruntuhan, Menara, Pasar, Pelabuhan) plus optional Hutan/Gua.
All are 1920x1080 RGBA fitted from ~1671x941 sources; native 1080p detail is
NOT delivered, so a native-resolution re-export is still outstanding. The five
essential plates were integrated as development candidates (visible in editor
F5, not in production exports) and passed actor grounding, boss, camera and HUD
checks at 1280x720, 1366x768 and 1920x1080; Pelabuhan foreground cargo does not
obstruct party or boss. Optional Hutan/Gua were evaluated and are NOT activated
(neither clearly improves the approved plates). Six essential terrain
transition atlases and the optional props remain missing; M8 stays open.
Verdicts and evidence: `Vector_Valley_M8_Battle_Backgrounds_Review.zip`.

### Status M8-A terrain transitions Rev1 (2026-12-14)

`Vector_Valley_M8_Terrain_Transitions_Rev1.zip` delivered all six essential
regional transition atlases. They are integrated as development-preview
overlay layers (editor F5 via DevelopmentPreview, legacy terrain in production
and headless). Requested follow-up: confirm the semantic material aliases per
region (especially Gua damp floor vs rubble, Menara dark border, Pelabuhan
stone quay) or supply a per-bank material ID list, and add organic edge
variation for long straight boundaries - the current masks repeat visibly.
M8-D optional props are still missing. Evidence:
`Vector_Valley_M8_Terrain_Review.zip`.
