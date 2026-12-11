# Panduan edit Vector Valley di Godot Editor

Panduan ini menjelaskan apa yang bisa diedit langsung di editor, apa yang belum,
dan cara memverifikasi perubahan. Latar arsitekturnya ada di
`docs/EDITOR_FIRST_ARCHITECTURE.md`.

## Buka project

1. Jalankan Godot 4.7.2, buka `E:/Tugas/Sem 3/Allin-PR/Tubes/vector-valley-godot`.
2. Scene dunia ada di `scenes/world/regions/` (`Kampung.tscn` ... `Pelabuhan.tscn`).
3. Buka salah satu scene tanpa menekan Play. Map penuh (terrain, jalan, air,
   pohon) harus langsung terlihat.

## Edit map (terrain)

Layer di tiap region scene:

- `Terrain` - semua tile darat (TileMapLayer).
- `Water` - semua tile air (TileMapLayer; animasi 3 frame dijalankan TileSet,
  3 fps).

Cara edit:

1. Pilih layer `Terrain` atau `Water` di Scene dock, buka tab TileMap di panel bawah.
2. Pilih tile dari `assets/world/terrain/terrain_tileset.tres` lalu paint/hapus di viewport.
3. Kolom 0-11 adalah terrain dasar (0 rumput, 1 pohon, 2 es/spesial, 3 angin,
   4 rumput tinggi, 5 jalan, 6 air, 7 bunga, 8 reruntuhan, 9 warung, 10 dermaga,
   11 pasir). Kolom 12-14 hanya untuk layer `Water`.
4. Baris tile = 8 varian per wilayah, wilayah `map_index` menempati
   baris `map_index * 8 .. +7`.
5. Simpan scene (Ctrl+S).

Aturan:

- Tile id 1 dan 6 padat: collision mengikuti tile yang dilukis.
- Jangan mengubah ukuran map di sini: lebar/tinggi tetap dari `maps.json`
  (`w x h`), dan sel harus menutup seluruh area. Runner
  `tests/world/run_region_terrain_tests.gd` akan melaporkan sel yang hilang,
  ganda, di luar batas, atau atlas yang tidak ada di TileSet.
- Air dianimasikan oleh TileSet: lukis hanya tile dasar kolom 12. Kolom 13-14
  adalah frame animasi, bukan tile terpisah. Regenerasi TileSet:
  `godot --headless --path . -s tools/build_terrain_tileset.gd`.

## Edit posisi entitas (NPC, peti, portal, gerbang, musuh, trainer, plate)

Semua sudah berupa `Marker2D` yang bisa dipilih dan digeser di region scene:

1. Buka region scene, pilih marker (mis. `npc_00-kampung-vektor_00-kakek-vektor`).
2. Geser di viewport atau isi Position di Inspector.
3. Jangan mengubah metadata `entity_kind` dan `entity_id`: keduanya stable id
   dari `data/legacy/v1/entities.json` yang mengikat dialod, quest, dan save.
4. Untuk menambah entitas: duplikat marker sejenis, isi `entity_id` dengan
   stable id baru yang valid, dan daftarkan datanya di kontrak legacy.

Anchor posisi (lihat `docs/region-scenes.md`): NPC `position + (8,8)`; sign/peti/
plate `tile * 16 + (8,8)`; portal pusat `rect`; gerbang `(rect_px.x + w/2, rect_px.y + h)`;
musuh `center`; trainer `patrol.a + (8,8)`.

## Edit visual entitas

Struktur visual tiap jenis entitas ada di `scenes/world/entities/`
(`Portal`, `Sign`, `Chest`, `Gate`, `Plate`, `Crate`, `Actor`, `NpcActor`,
`EnemyActor`, `TrainerActor`, `PlayerActor`). Buka scene-nya dan edit node
`Sprite`/`Glow`/`Shadow` langsung di editor. Properti yang dibuka di root
(`scripts/world/entity_visual.gd`): `visual_height`, `sprite_offset`,
`shadow_scale`, `glow_color`, `glow_scale`.

`WorldView` meng-instance scene ini saat membuat entitas dan hanya mengisi
tekstur yang dihasilkan runtime; posisi entitas tetap dari marker region.
Bila scene tidak ada, view membangun node lama sebagai fallback.

## Tuning gameplay

Buka `core/tuning/game_tuning.tres` di FileSystem. Semua grup (Movement, World,
Battle, Battle pacing) muncul di Inspector; ubah angka lalu simpan. Script
membacanya lewat `preload` yang sama.

## UI

Scene UI ada di `scenes/ui/` (Vector Flow menu, hub, HUD, puzzle, battle).
Buka scene-nya dan edit node/layout langsung. Sebagian halaman masih diisi
runtime dari script; strukturnya ada di scene.

Theme Vector Flow tersimpan di `assets/ui/vector_flow_theme.tres` dan bisa
diedit lewat Inspector (battle memakainya via `VfTheme.load_theme()`). Bila
theme diubah dari kode, bake ulang:

```
godot --headless --path . -s tools/bake_ui_theme.gd -- --force
```

Penjaga drift di `tests/ui/run_tests.gd` membandingkan resource tersimpan
dengan theme kode.

Atmosfer HD-2D ada di `scenes/vfx/Atmosphere.tscn` (CanvasLayer + quad shader,
properti `region`, `tint_strength`, `vignette_strength`, `reduced_motion`,
`tier`). WorldView meng-instance scene ini; tint per wilayah dan kekuatan
shader diatur `resources/world/atmosphere_presets.tres`
(WorldAtmospherePresets, edit di Inspector).

## Konten RPG (item, skill, quest, dialog, party)

Konten dibaca dari `resources/legacy/*.tres` (LegacyContentDocument) lewat
`LegacyContent.load_document()`. Edit payload di Inspector; JSON legacy di
`data/legacy/v1/` tetap jadi fallback dan kontrak. Bake ulang dari JSON:

```
godot --headless --path . -s tools/bake_legacy_content.gd -- --force
```

Verifikasi: `godot --headless --path . -s res://tests/data/run_legacy_content_tests.gd`
(struktur, id unik, referensi skill; bukan pembanding JSON).

## Animasi pemain

`resources/characters/player_frames.tres` (SpriteFrames) berisi animasi
`idle`, `walk` (art modern) dan `idle_legacy`, `walk_legacy` (art Aseprite lama).
Scene `PlayerActor.tscn` memakai `AnimatedSprite2D` bernama `Anim`; pemilihan
frame dan timing tetap di `world_view.gd`.

## Battle dan sinematik

Layout arena (`formation_points`, `enemy_anchor`, rasio tinggi) adalah properti
`@export` di `BattleArena`, bisa diubah dari Inspector `BattleScene.tscn`.
Art hero/musuh dirender `ActorSlot` (`scenes/battle/ActorSlot.tscn`): Sprite2D
plus AnimationPlayer dengan animasi `idle`, `idle_enemy`, `attack`, `hurt`,
`hit`, `break` yang bisa diedit di panel Animation. Teks/efek oleh
`BattleArenaOverlay`. Timing sinematik "Kristal di Timur" ada di
`resources/cinematics/east_crystal_timing.tres` (`CinematicTiming`), dan
timeline `AnimationPlayer` sudah dibaked ke `scenes/cinematics/KristalTimur.tscn`
(11 track, 16,17 dtk) sehingga bisa diedit di panel Animation. Runtime memakai
timeline authored; bila dihapus, timeline digenerate dari `CinematicScript`.
Bake ulang setelah mengubah data cerita/timing:

```
godot --headless --path . -s tools/bake_cinematic_timeline.gd -- --force
```

## Tool bake (hati-hati)

`tools/bake_region_terrain.gd` menulis ulang layer terrain dari `maps.json`:

```
godot --headless --path . -s tools/bake_region_terrain.gd -- --region=Kampung
godot --headless --path . -s tools/bake_region_terrain.gd -- --force
```

Tanpa `--force`, scene yang sudah punya layer Terrain/Water dilewati. Tool ini
TIDAK boleh dijalankan untuk menimpa editan manual tanpa persetujuan.

## Verifikasi setelah edit

```
export VV_QA_SAVE_ROOT="E:/Hermes/cache/scratch/vv_qa_saves"
<godot> --headless --path . -s tests/world/run_region_terrain_tests.gd
<godot> --headless --path . -s tests/world/run_region_layout_tests.gd
<godot> --headless --path . -s tests/world/run_tests.gd
<godot> --headless --path . res://tests/world/PlaythroughRunner.tscn -- --plan=main
```

Map yang diedit tetap harus bisa ditelusuri bot (portal, gerbang, collision).
Playthrough bukan pengganti pemeriksaan visual: buka scene-nya di editor.

Catatan WebAssembly: build Web QA diekspor dengan
`<godot> --headless --path . --export-debug 'Web QA' build/web/index.html`,
lalu disajikan dengan `python -m http.server` di dalam `build/web`.

## Yang belum editable

Frame sprite battle (ayun senjata, pose kena, Break) dan frame NPC/musuh
menunggu art final; yang ada sekarang baru animasi transform/posisi dari pose
tunggal. Rencana migrasinya ada di `docs/EDITOR_FIRST_ARCHITECTURE.md`.
