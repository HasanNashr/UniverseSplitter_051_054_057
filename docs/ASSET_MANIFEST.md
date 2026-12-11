# Asset manifest - Vector Valley

Every asset that enters the project is recorded here with its source,
dimensions, purpose, status and known limitations. Status is one of:

- `integrated` - dipakai game nyata dan sudah diverifikasi.
- `benchmark` - dipakai dan diverifikasi di scene benchmark, belum di map utama.
- `ready` - lolos validasi teknis, belum dipakai.
- `reference` - hanya referensi visual, bukan art jadi.
- `pending` - masih perlu dikerjakan sebelum layak dipakai.

## Karakter (field, 4 arah)

Sumber atlas: `assets/source/vector_valley_pack/characters/<nama>/<nama>_96x96.png`
Runtime: `assets/world/actors/pack/<nama>.png` (384x384 RGBA, cell 96x96).
SpriteFrames: `resources/characters/pack_<nama>_frames.tres` -
region 96x88 per frame (kaki di dasar), animasi `idle_<arah>` dan `walk_<arah>`
(4 frame, 7 fps), metadata `pack_actor` + `target_height` = 32.

| Asset | Ukuran tubuh | Tujuan | Status | Batasan |
| --- | --- | --- | --- | --- |
| Vektor frames | 71 px | Pemain field | integrated (PlayerActor.tscn) | hanya idle/walk; tanpa animasi tempur |
| Lina frames | 71 px | Party/NPC | benchmark | idem |
| Bram frames | 78 px | Party/NPC | benchmark | idem |
| Sari frames | 69 px | Party/NPC | benchmark | idem |

Tidak ada portrait, ekspresi, menu illustration, atau animasi combat di paket.

## Prop kampung

Sumber: `assets/source/.../props/game_scale/*.png` (trim transparan).
Runtime PNG: `assets/world/props/kampung/*.png`.
Scene reusable: `scenes/world/props/kampung/*.tscn` (Node2D y-sort + Sprite2D +
ContactShadow + StaticBody2D footprint + `prop_visual.gd` dengan `prop_id` dan
`collision_enabled`).

| Asset | Ukuran | Tujuan | Status | Batasan |
| --- | --- | --- | --- | --- |
| house_red | 127x132 | Rumah utama | benchmark | tanpa frame jendela terpisah |
| house_thatch | 115x118 | Rumah varian | benchmark | idem |
| tree_green | 105x120 | Pohon | benchmark | trunk sama dengan tree_pink |
| tree_pink | 110x122 | Pohon sakura | benchmark | palette swap |
| well | 86x101 | Landmark plaza | benchmark | skala perlu 0.5 di dunia 16 px |
| market_stall | 113x97 | Warung | benchmark | idem |
| fence | 133x52 | Pagar | benchmark | elevasi datar, density kasar |
| bridge_wood | 121x76 | Jembatan | benchmark | perspektif samping |
| lamp_post | 53x107 | Lampu jalan | benchmark | silhouette tipis |
| signpost | 62x77 | Papan arah | benchmark | terlalu sederhana |
| chest_red | 60x51 | Peti | benchmark | idem |
| crate | 53x54 | Dekorasi pasar | benchmark | - |
| barrel | 49x57 | Dekorasi pasar | benchmark | - |
| flower_bush | 75x64 | Dekorasi | benchmark | - |

Belum ada prop interior, dungeon, atau hutan di paket.

## Terrain

| Asset | Ukuran | Tujuan | Status | Batasan |
| --- | --- | --- | --- | --- |
| village_32px_atlas.png | 320x320 RGB | Atlas asli | reference | grid 1 px terbakar |
| village_32px_atlas_clean.png | 320x320 RGB | Atlas siap tile | benchmark | sampler, bukan autotile penuh |
| kampung_pack_tileset.tres | 10x10 tile 32 px | TileSet editable | benchmark | collision hanya untuk 4 tile air |

## Scene benchmark

`scenes/world/benchmark/KampungBenchmark.tscn` - Node2D dengan `Ground` dan
`Decals` (TileMapLayer 32 px @ 0.5), `Props` (14 jenis prop), `Actors` (4
karakter), `Lights`, `Ambient`, `Atmosphere` (region village), `Camera2D`.
Status: benchmark tervalidasi lewat capture + vision. Belum menggantikan map
Kampung di game utama karena map itu data-driven dan sudah lolos playthrough.

## Ikon, background, concept board

| Asset | Status | Alasan |
| --- | --- | --- |
| icons/board_crops (33) | pending | latar gelap terbakar, tanpa alpha |
| backgrounds/preview (4) | reference | plate datar, bukan layer |
| concept_boards (6) | reference | label, desain tidak konsisten, skala campur |
| source_art (6 sheet) | reference | sumber asli, disimpan utuh |
| qa contact sheets | reference | bukan screenshot engine |

## Portrait generated (batch Phase 2)

Sumber: `assets/source/generated/portraits/` (ComfyUI SD1.5 + IP-Adapter dari
sprite kanonik; keputusan lengkap di
`evidence/asset_phase2/analysis/portrait_decisions.md`).

| Asset | Ukuran | Status | Batasan |
| --- | --- | --- | --- |
| vektor_illustration_1 | 512x640 | ready (accepted) | belum di-wire ke UI |
| lina_illustration_1 | 512x640 | ready (accepted) | belum di-wire ke UI |
| bram_illustration_1 | 512x640 | ready (accepted) | belum di-wire ke UI |
| vektor_pixel_1 | 512x640 | ready (variant) | style pixel, belum di-wire |
| sari_illustration_1-4 | 512x640 | pending | 4 percobaan, warna rok menyimpang dari desain kanonik |

Kebijakan artwork sekarang: artwork visual original diproduksi tim artwork
ChatGPT. Permintaan aset ada di `docs/ASSET_PRODUCTION_REQUESTS.md`; portrait
yang sudah diterima dipertahankan dan tidak dihapus.

## Integrasi decor kampung

`scenes/world/regions/Kampung.tscn` punya node `Decor` (15 prop lamp/bush,
collision dimatikan) yang di-instance runtime oleh `world_view.gd` lewat
`region_layout.decor()`. Dibake oleh `tools/bake_kampung_decor.gd`.
Status: integrated, playthrough main/full PASS.

## Asset Pack Vol. 2 / P0 Batch A (eksternal, tim artwork ChatGPT)

Sumber asli dipertahankan utuh di `assets/source/vector_valley_pack_vol2/`.
Tool integrasi: `tools/build_vol2_resources.gd`,
`tools/build_vol2_test_scenes.gd`.

| Asset | Ukuran | Status | Batasan / hasil |
| --- | --- | --- | --- |
| chr_vektor/lina/bram/sari_idle_breath | 192x384, 2 kolom x 4 arah, cell 96x96, kaki y=88, 4 fps | integrated | Motion test di gameplay scale: upper-body lift, kaki tetap, dibaca sebagai breathing (keep), bukan bobbing |
| chr_*_walk | 384x384 | rejected as upgrade | Hanya repackaging walk lama; tidak mengganti apa pun |
| ter_kampung_grass_blob | 384x384, 141 tile, 47 mask x 3 varian | integrated (visual) | TileSet editable `kampung_vol2_tileset.tres`; dipakai sebagai `VisualTerrain` di Kampung.tscn; tidak ada mirror-pad |
| ter_kampung_water_shore | 384x384, idem | integrated (visual) | Collision penuh per tile air; shore tetap bagian tile air |
| ter_kampung_stone_path | 384x384, idem | benchmark | Plaza batu di KampungBenchmarkV2; belum dipakai di map utama |
| ter_kampung_dirt | 128x32, 4 fill | integrated (visual) | Fill jalan tanah di VisualTerrain |
| ter_kampung_fills | 160x96, 15 fill | ready | Belum dipakai |
| chr_sari_portrait_card_96 (Batch B Rev2) | 96x96 RGBA, binary alpha | integrated | Dipakai di party detail card 96x96 sebagai `assets/ui/portraits/sari.png`; lolos uji UI nyata; SVG lama dipensiunkan ke `assets/source/vector_valley_pack_vol2_batchb_rev2/superseded/` |
| chr_sari_portrait_neutral (Batch B Rev2) | 512x640 RGBA, binary alpha | accepted (not wired) | Belum ada slot portrait lebih besar dari 96px di UI saat ini; disimpan sebagai source |
| chr_sari_portrait_halfbody_alt (rev1) | 512x640 RGBA | rejected | Framing alternatif revisi 1, tidak dipakai |
| VisualTerrain (Kampung) | TileMapLayer 64x48 | integrated | Sumber collision tetap layer Terrain/Water lama; layer ini hanya visual dan editable |
| KampungBenchmarkV2.tscn | scene | benchmark | Copy benchmark lama dengan Ground repainted; prop/aktor/lampu/kamera identik |
| TerrainMaskTest.tscn | scene | test | Panel 3 family, mask edge/corner/hole/thin/diagonal; diverifikasi via render Godot + vision |

Mask mapping memakai JSON supplier (N=1, NE=2, E=4, SE=8, S=16, SW=32, W=64,
NW=128; diagonal hanya aktif bila dua cardinal di dekatnya foreground).

Migrasi ke map utama (Batch B): `VisualTerrain` dibake ke Kampung.tscn dengan
`tools/bake_kampung_visual_terrain.gd`; runtime menampilkannya lewat
`region_layout.visual_terrain()` + `world_view.gd`. Layer collision lama
(`Terrain`/`Water`) tidak diubah, jadi collision, portal, NPC, quest dan save
identik. Editor tetap melihat dan mengedit layer visual ini.

## Asset Pack Vol. 2 Batch C (environment) dan Batch D (UI)

Sumber asli: `assets/source/vector_valley_pack_vol2_batchc/` dan
`assets/source/vector_valley_pack_vol2_batchd/` (utuh, tidak diedit).

### Batch C - 12 prop environment

Scene reusable: `scenes/world/props/environment/*.tscn` (Sprite2D +
ContactShadow + footprint gedung + `prop_visual.gd`). Di-instance ke node
`Decor/BatchC` di `Kampung.tscn` (29 instance setelah refinement) oleh
`tools/bake_kampung_environment.gd`. Skala 0.5 (jitter 0.92-1.06 untuk flora);
hanya 3 gedung yang punya collider footprint, dekorasi tanpa collision sehingga
collision map lama tidak berubah.

Penempatan: gedung di rumput pinggir jalan, vegetasi di rumput terbuka, dengan
klaim overhang sesuai tinggi sprite (pohon 3x5 sel) sehingga kanopi tidak
menutupi jalan, rumah, marker entitas, atau tepi peta. Runtime
(`world_view.gd`) menempatkan tiap prop sebagai child `Actors` yang y-sort
sendiri agar kedalaman prop/karakter benar, dan pohon memudar (alpha 0.34)
saat pemain berjalan di belakangnya.

| Asset | Ukuran | Status | Catatan |
| --- | --- | --- | --- |
| shop_blue | 154x160 | integrated | 3/4 view, silhouette kuat |
| inn | 160x150 | integrated | sign menggantung memperlebar bbox |
| house_small | 152x160 | integrated | - |
| tree_oak_large | 153x160 | integrated | elevasi depan, cocok dengan gaya map |
| bush_round | 48x40 | integrated | - |
| rock_small | 32x22 | integrated | kontras rendah di tanah gelap |
| grass_wild | 32x28 | integrated | - |
| stump | 48x29 | integrated | - |
| rock_cluster | 48x23 | integrated | - |
| flower_white | 32x29 | integrated (pending) | silhouette tipis, perlu cek 1x |
| flower_pink | 32x30 | integrated (pending) | idem |
| fern | 32x21 | integrated (pending) | paling lemah, hampir hilang di 1x |

### Batch D - ikon UI dan prompt

Runtime: `assets/ui/icons/vol2/` (33 ikon 48px), `assets/ui/icons/vol2_2x/`,
`assets/ui/prompts/vol2/` (8 prompt), `assets/ui/prompts/vol2_2x/`. SVG master
tetap di source. Registry pemetaan: `scripts/ui/vol2_icon_map.gd`.

| Kelompok | Status | Catatan |
| --- | --- | --- |
| item:tonik -> ui_icon_potion_red | integrated | Ditampilkan di slot `ItemIcon` kartu Inventori; terverifikasi di UI nyata |
| 22 skill id -> ikon | partially integrated | Ikon tampil di baris pohon skill halaman Skill & Job lewat `Button.icon` (dipetakan dari stable id); belum ada slot di battle command/equipment |
| prompt interact/menu | mapped | InputMap nyata: interact=E/Space/Enter, menu=Escape/M |
| prompt a/b/mouse | rejected untuk UI | Tidak ada binding gamepad/mouse di InputMap |
| ikon ambigu (prism, star, triangle, coordinate, projection, direction) | pending | Terlalu kabur pada ukuran kecil |

## Tool dan pipeline

- `tools/vector_valley_pack.py` - staging, pembersihan grid atlas, validasi.
- `tools/build_pack_resources.gd` - SpriteFrames, TileSet, prop scenes,
  `PackActor.tscn`.
- `tools/build_kampung_benchmark.gd` - komposisi scene benchmark.
- `tests/benchmark/BenchmarkCapture.tscn` - capture screenshot untuk QA.
