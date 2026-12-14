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

## Asset Pack Vol. 3 (combat P0)

Sumber asli utuh: `assets/source/vector_valley_pack_vol3_combat_p0/`.
Runtime: `assets/world/actors/vol3/` (enemy/boss strips), `assets/vfx/vol3/`
(9 strip VFX), `assets/world/props/vol3/` (revisi flower/fern).
Resource editable dibangun oleh `tools/build_vol3_combat_resources.gd` dan
`tools/build_vol3_terrain_benchmark.gd`.

### Prop revisi (menggantikan Batch C)

Dibandingkan pada skala gameplay 0.5 di atas rumput: ketiganya lebih terbaca
dari Batch C (siluet lebih padat). Scene prop yang ada diperbarui (anchor
(16,31), offset -16), Batch C tetap di `assets/source/`.

| Asset | Ukuran | Status | Catatan |
| --- | --- | --- | --- |
| flower_white | 32x32 | integrated | menggantikan 32x29 |
| flower_pink | 32x32 | integrated | menggantikan 32x30 |
| fern | 32x32 | integrated | menggantikan 32x21 |

### Enemy dan boss

`resources/characters/enemy_frames_vol3.tres` (SpriteFrames editable; sel 96
untuk slime/bat/shade, 128 golem, 192 boss; fps dari metadata; meta
`anchor_margin`=8). `EnemyActor.tscn` memakai resource ini; `enemy_frames.tres`
lama tetap ada sebagai fallback.

| Asset | Status | Catatan |
| --- | --- | --- |
| ene_bat_idle (kind_1) | integrated | kind_1 = Kelelawar Gua; flipbook lapangan 4 frame 8 fps |
| ene_slime_idle | staged | kind_0 = Lumut Liar (makhluk lumut), bukan slime; identitas tidak cocok |
| ene_golem_idle | staged | kind_2 = Penjaga Prisma; kecocokan identitas belum terverifikasi |
| ene_shade_idle | staged | kontras rendah; kind_3 belum dipakai entitas |
| ene_slime_battle | staged | dipisah: slime_battle_idle (1 frame) dan slime_battle_hurt (2 frame); belum ada musuh slime |
| boss_kristal_idle/attack | integrated (idle), attack siap | kind 4 (Penjaga Prisma, boss kristal) memakai boss_idle di battle lewat slot SpriteFrames; boss_attack diputar saat fase ENEMY_ANIM lalu kembali idle lewat sinyal selesai |

### Arsitektur battle actor (SpriteFrames native)

`scenes/battle/ActorSlot.tscn` sekarang punya `Motion/Frames`
(AnimatedSprite2D, kosong default) plus marker `VfxAnchor`, `DamageAnchor`,
`TargetAnchor` yang bisa digeser di editor. `scripts/battle/actor_slot.gd`
menyediakan `set_frames()`, `fit_frames()`, `has_frames_animation()`,
`clear_frames()` dan sinyal `frames_finished`; state animasi terpisah dari
logika combat. Registry identitas terverifikasi: `scripts/battle/enemy_presentation.gd`
(kind 0 Lumut Liar, 1 Kelelawar Gua, 2 Penjaga Prisma, 4 boss).

### Animasi battle party (Vol. 4A)

Sumber utuh: `assets/source/vector_valley_pack_vol4a_party_battle/`; runtime
`assets/world/actors/vol4a/`. Satu SpriteFrames per karakter (tanpa sheet
bersama), dibangun `tools/build_vol4a_party_frames.gd`:
`resources/characters/party_<nama>_battle_frames.tres` (sel 128x128, ground
line y=120, fps/loop dari metadata). Pemetaan index ally terverifikasi dari
`data/legacy/v1/party.json`: 0 Vektor, 1 Lina, 2 Bram, 3 Sari.

Diterima per karakter (6 dari 7): battle_idle, guard, hit, victory, defeat
untuk semua; cast untuk Vektor/Lina/Bram; attack untuk Bram/Sari.
Ditolak: vektor attack (pedang tidak konsisten/terpotong), lina attack (pedang,
kanonik busur), bram defeat (frame terpotong), sari cast (mirip attack).
Kandidat ditolak tetap di source; animasi yang ditolak memakai fallback statis
CombatArt. Event battle yang sudah ada dipetakan ke animasi (attack, hit,
guard, cast untuk skill HEAL) dan kembali ke idle lewat sinyal selesai.

### Battle background berlapis

`scenes/battle/BattleBackground.tscn` + `scripts/battle/battle_background.gd`:
Far/Middle/Near TextureRect (target 480x320), Grade, slot Particles, dan
PointLight2D; parallax per layer bisa diatur dari Inspector, drift mengikuti
reduced motion. Di-instance di dalam Arena; arena melewati draw backdrop lama
saat node ini ada. Layer Far memakai backdrop lama sebagai fallback sampai art
eksternal datang; Middle/Near sengaja kosong (bukan artwork pengganti).

### VFX

`resources/vfx/vfx_frames_vol3.tres` (9 animasi `vfx_*`, frame 64x64, anchor
tengah, 12 fps, tanpa loop). Scene reusable: `scenes/vfx/VfxStrip.tscn`
(AnimatedSprite2D + `vfx_strip.gd`, export `frames`, `effect_id`, `fps_override`,
`blend_additive`). Terpasang di `BattleScene` lewat node `Arena/CombatVfx`,
dipanggil saat fase PLAYER_ANIM/ENEMY_ANIM berdasarkan SkillKind nyata
(ATTACK->crystal_slash, HEAVY->impact, HEAL->healing, GUARD->shield) dan
dilewati saat reduced motion.

| Asset | Status | Catatan |
| --- | --- | --- |
| crystal_slash, impact, healing, shield | integrated | dipetakan ke SkillKind di battle |
| fire, ice, wind, thunder, vector_math | staged | belum ada sistem elemen di game; tidak dipaksakan |

### Terrain regional

TileSet + scene benchmark terisolasi per keluarga:
`assets/world/terrain/vol3_<family>_tileset.tres` dan
`scenes/world/benchmark/Vol3Terrain<Family>.tscn` (ForestGrass, ForestWater,
DungeonWall, InteriorWood). Hanya 47 sel mask yang ada dipakai; peering bit
Godot di-set dari mask N/NE/E/SE/S/SW/W/NW; tanpa mirror padding. Layer
dipaint lewat matcher terrain Godot (blob, lubang, jalur 1 tile, kontak
diagonal) plus galeri mask. Ini material tanah parsial - belum dipakai di
region playable dan tidak mengubah collision.

#### M8-A transisi terrain Rev1 (2026-12-14)

`Vector_Valley_M8_Terrain_Transitions_Rev1.zip` (6 atlas 256x128, 16x16,
128 slot, mask kardinal kustom + patch diagonal - bukan peering bit Godot).
Sumber dan metadata di `assets/world/terrain/m8/`; adaptasi palet per region
`<region>_adapted.png`; TileSet editable `<region>_tileset.tres`; bake
deterministik lewat `tools/bake_m8_terrain_transitions.gd` menjadi layer
`VisualTerrain` sparse di `scenes/world/regions/*.tscn` (region 2-7). Layer
murni visual di atas terrain legacy: tile id, collision, aturan air/es,
portal, puzzle, NPC dan progresi tidak berubah. Metadata
`development_preview` membuat layer hanya tampil lewat
`DevelopmentPreview` (editor F5/qa_bridge); build produksi dan run headless
memakai terrain lama, `--legacy-art` menyembunyikannya. Bank yang aktif per
region dan alias material yang belum pasti dicatat di
`docs/AGENT_HANDOFF.md`; M8 belum selesai.

## Asset Pack Vol. 5 (battle backgrounds)

Sumber utuh: `assets/source/vector_valley_pack_vol5_battle_backgrounds/`.
Runtime: `assets/battle/vol5/{kampung,hutan,danau,gua}/{far,middle,near}.png`.
Preset editable per region: `resources/battle/backgrounds/region_<id>_<slug>.tres`
(BattleBackgroundPreset) di-assign ke export `presets` pada
`scenes/battle/BattleBackground.tscn`.

Pemetaan region terverifikasi (maps.json): 0 Kampung, 1 Hutan, 2 Danau,
3 Gua. Region 4-7 belum punya art dari paket Vol.5 ini dan tetap memakai backdrop
lama sampai M8 Rev1 (di bawah). Review visual komposit resolusi penuh: tidak ada
seam, cut edge di area main, checkerboard, atau duplikasi yang jelas - keempatnya
diterima. Catatan lama: layer Far saja punya smear vertikal di bawah (ditutup
Middle pada komposit); Gua paling gelap/ramai untuk karakter gelap; Hutan
kontras terendah untuk musuh hijau; menara terang Kampung di kanan-atas
bersaing dengan UI. Parallax mengikuti saran paket (0/0.02/0.04), offset
di-clamp 6 px agar tidak ada tepi kosong, drift mengikuti reduced motion.

### M8 battle plates Rev1 (2026-12-14)

`Vector_Valley_M8_Battle_Backgrounds_Rev1.zip` menambah plate landscape
1920x1080 (opaque RGBA, hasil fit dari sumber ~1671x941 - tanpa detail 1080p
native) di `assets/battle/vol5/{lake,reruntuhan,menara,pasar,pelabuhan}/landscape_plate.png`.
Preset baru `region_04_reruntuhan.tres`, `region_05_menara.tres`,
`region_06_pasar.tres`, `region_07_pelabuhan.tres`; `region_02_danau.tres`
memakai plate dengan layer lama sebagai fallback. Semua plate M8 baru punya
`landscape_plate_development_only = true`: tampil di editor F5/`qa_bridge`
lewat `DevelopmentPreview`, sementara build produksi dan run headless tetap
memakai art lama; `--legacy-art` mengembalikan art lama secara eksplisit.
Kandidat opsional Hutan/Gua tidak diaktifkan (tidak terbukti lebih baik dari
plate yang disetujui). Filter linear untuk plate (di bawah 1:1), sprite/UI
tidak berubah. Region 4-7 tetap memakai `region_default` BattlefieldProfile:
kaki aktor 0.784-0.852 ada di dalam band artwork 0.73-0.91.

## Asset Pack Vol. 6 (Vector Flow menu artwork)

Sumber utuh: `assets/source/vector_valley_pack_vol6_vector_flow/`. Runtime:
`assets/ui/art/menu_illustrations/{vektor,lina,bram,sari}.png` (1024x1024).
Diterima: empat ilustrasi utama (satu set konsisten; dipetakan lewat identitas
ally terverifikasi 0 Vektor, 1 Lina, 2 Bram, 3 Sari). Ditolak: varian
alternatif Vektor (half-body dinamis, siluet lebar, potongan pinggang kasar -
tidak cocok dengan kuartet bust). Portrait piksel 96x96 tetap dipakai untuk
elemen kecil; ilustrasi tidak menggantikan sprite gameplay.

Prototipe halaman Regu: ilustrasi penuh di stage kanan dengan mask diagonal
(`assets/shaders/vf_diagonal_mask.gdshader`), garis geometri sejajar mask,
tipografi nama 34 px, plate menyempit ke 62% kiri, dan wipe 0.22 detik saat
ganti karakter (Tween pada parameter shader, interruptible, reduced-motion
aware). Scene tetap Control/TextureRect native yang bisa diedit di editor.

### Vol.6B/C - kandidat portrait dan komponen SVG

Sumber: `assets/source/vector_valley_pack_vol6bc_ui/`. Empat portrait 96x96
(crop ilustrasi, ber-antialias) DITOLAK sebagai set: Bram tidak terbaca di
32 px, Lina kontras rendah, dan mencampurnya dengan portrait pixel-art yang
sudah diterima merusak konsistensi. Portrait Sari lama tetap dipakai.
Komponen SVG runtime: `assets/ui/svg/vol6bc/` (8 file, editable).
Dipakai: `ui_vf_selection_wedge` (stylebox pressed nav), `ui_vf_vector_orbits`,
`ui_vf_diagonal_ribbon`, `ui_vf_corner_bracket` (dekorasi latar shell).
Belum dipakai: focus_cursor, gauge_cap, gauge_track, tab_underline.

## Vector Flow V2 (prototipe presentasi)

Scene native terpisah dari shell lama: `scenes/ui/v2/VectorFlowMenuV2.tscn`,
`VectorFlowNavigationV2.tscn`, `VectorFlowPartyV2.tscn`,
`VectorFlowTransitionsV2.tscn`, dan `VectorFlowPreviewV2.tscn` (preview editor
dengan data contoh, tanpa menyentuh VfData/RpgSession). Theme reusable:
`resources/ui/vector_flow_v2_theme.tres`. Komposisi 1280x720: navigasi
x40-270, informasi x300-750, artwork x720-1280 (overlap 30 px), tanpa header
solid; meta kontekstual di kanan atas. Menu lama tetap jadi fallback fungsional
dan tidak diubah. ProjectSetting `vector_flow/use_v2` (default false) bisa
menukar menu pause ke V2.

## Hutan Titik visual terrain

`tools/bake_hutan_visual_terrain.gd` -> `VisualTerrain` di
`scenes/world/regions/Hutan.tscn` (160x160) memakai atlas Vol.3: forest grass
47-mask, forest water shore 47-mask, dan fill tanah hutan untuk jalan.
TileSet gabungan editable: `assets/world/terrain/vol3_hutan_tileset.tres`.
Layer collision legacy tidak diubah (sumber otoritatif); NPC, portal,
encounter, quest, puzzle dan save tetap. Batas persegi clearing besar berasal
dari bentuk map legacy (tile 5), bukan transisi yang hilang.

## Prop hutan Vol.7A

Sumber utuh: `assets/source/vector_valley_pack_vol7a_forest_props/`. Runtime:
`assets/world/props/forest/`; scene reusable: `scenes/world/props/forest/*.tscn`
(Node2D + Sprite2D + ContactShadow + prop_visual, collision nonaktif, tanpa
Body). Diterima 14 dari 16; ditolak wildflower_cluster dan mushroom_cluster
(tidak terbaca di skala 0.5). Dikomposisikan ke `Decor` (y-sort) Hutan oleh
`tools/bake_hutan_decor.gd` (seed 7701, 50 instance: 4 oak, 4 moss oak,
3 pine, 3 gold birch, 2 ruin arch, 3 pillar, 2 crystal shrine, 3 crystal
cluster, 3 rock besar, 5 rock kecil, 3 log, 3 stump, 6 bush, 8 fern). Aturan:
hanya sel rumput, jalan/air/marker entitas direservasi, footprint kanopi
diklaim, pohon hanya dekat tepi hutan. Tidak ada collider baru dan rute
walkable tidak diubah.

## Jalur hutan Vol.7B

Sumber: `assets/source/vector_valley_pack_vol7b_forest_path/`. Atlas runtime:
`assets/world/terrain/pack/ter_forest_dirt_path_blob.png` (47 mask x 3 varian,
tanah foreground di atas rumput). Dipakai sebagai source 3 di
`tools/bake_hutan_visual_terrain.gd`: sel jalan memilih tile dari mask jalan,
rumput dan air tetap memakai resource Vol.3 yang sudah ada. TileSet Hutan
editable: `assets/world/terrain/vol3_hutan_tileset.tres`. Collision legacy
tidak berubah; topologi map persegi tetap, hanya transisi di dalam sel jalan
yang membaik.

## Tool dan pipeline

- `tools/vector_valley_pack.py` - staging, pembersihan grid atlas, validasi.
- `tools/build_pack_resources.gd` - SpriteFrames, TileSet, prop scenes,
  `PackActor.tscn`.
- `tools/build_kampung_benchmark.gd` - komposisi scene benchmark.
- `tests/benchmark/BenchmarkCapture.tscn` - capture screenshot untuk QA.
