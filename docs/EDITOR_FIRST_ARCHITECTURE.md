# Editor-first architecture (Phase 15)

Status: irisan map selesai dan tervalidasi. Entitas memakai scene entitas
reusable, atmosfer/lighting, Theme UI, konten RPG, dan animasi pemain sudah
berupa resource yang bisa diedit. Battle dan timeline sinematik baru sebagian
(layout/timing diekspor); arena dan timeline masih dibangun runtime dan
dicatat sebagai sisa pekerjaan di bagian akhir.

## Akar masalah (audit)

Saat `scenes/world/regions/Kampung.tscn` dibuka di editor, yang tampil hanya
gizmo Marker2D. Penyebabnya:

- `scripts/world/region_layout.gd` hanya membaca `Marker2D` (`entity_kind`,
  `entity_id`) dari region scene; tidak ada konten visual di sana.
- `scripts/world/world_view.gd` membangun seluruh dunia saat runtime:
  `_rebuild_map()` membuat `TileMapLayer` Terrain/Water dan mengisi tiap sel
  dari `data/legacy/v1/maps.json` (baris variasi dari `hash(tile)`),
  `_build_props()` / `_build_actors()` membuat sprite pohon, bangunan, NPC,
  musuh, peti, dan portal lewat GDScript, dan air dianimasikan dengan menulis
  ulang sel tiap beberapa frame.
- `scripts/world/world_defs.gd` menjadikan `maps.json` satu-satunya sumber
  kebenaran tile, collision, dan ukuran map.
- `scripts/world/world_proof.gd` merangkai view, HUD, menu, battle, dan
  puzzle di runtime.

Jadi Godot dipakai sebagai renderer runtime, bukan sebagai authoring surface.

## Yang diubah untuk map

1. `assets/world/terrain/terrain_tileset.tres` - TileSet tersimpan (12x64 tile
   dasar 32px + 3 frame animasi air per baris; 8 varian x 8 wilayah). Animasi
   air dimiliki TileSet, bukan ditulis ulang runtime tiap frame.
2. `tools/bake_region_terrain.gd` - membake `maps.json` ke region scene sebagai
   dua `TileMapLayer`:
   - `Terrain`: setiap sel non-air, atlas `(id tile, baris variasi)`;
   - `Water`: setiap sel air (id 6), atlas `(kolom frame 0, baris variasi)`.
   Baris variasi memakai hash yang sama dengan runtime lama, jadi bake pertama
   mereproduksi tampilan sebelumnya persis. Tanpa `--force` tool tidak menimpa
   layer yang sudah ada.
3. Kedelapan region scene di `scenes/world/regions/` sekarang berisi map penuh
   yang terlihat di editor, bukan hanya marker.
4. `region_layout.gd` membaca sel `TileMapLayer` selain marker.
5. `world_defs.gd` memakai sel scene sebagai sumber tile (dan karena itu
   collision) ketika region layout dipasang; kontrak JSON tidak dimutasi,
   hanya disajikan lewat view per map.
6. `world_view.gd` memakai atlas yang dilukis di editor (termasuk baris variasi
   dan kolom air) dan hanya memakai hash/fallback bila scene tidak menyediakan.
   `maps.json` tetap dipakai untuk map yang belum punya layer.

## Bukti validasi

- Bake Kampung lalu playthrough main: 3411 tick - identik sebelum refactor.
- Setelah 8 wilayah dibake, playthrough full: 9218 tick, ending tercapai,
  tanpa teleport/state writes - identik.
- world 372, region layout 671, region terrain struktural 335.922 pemeriksaan.
- `godot --headless --editor --path . res://scenes/world/regions/Kampung.tscn --quit`
  selesai tanpa error: scene terbuka di editor.
- Ekspor Web QA dan boot di Chromium dijalankan setelahnya (lihat laporan sesi).

## Sisa pekerjaan menuju "semua editable di editor"

| Area | Kondisi sekarang | Langkah berikutnya |
| --- | --- | --- |
| Map terrain | Editable di scene | Selesai |
| Entitas (NPC, peti, portal, musuh) | Penempatan: Marker2D. Visual: scene entitas reusable di `scenes/world/entities/` (Sprite2D/Glow/Shadow + `@export`), runtime meng-instance scene dan hanya mengisi tekstur | Tambahkan komponen scene lain (particle, label nama) sesuai kebutuhan |
| Karakter/animasi | Pemain memakai `AnimatedSprite2D` + `resources/characters/player_frames.tres` (SpriteFrames editable); timing frame tetap di kode | Frame NPC/musuh saat art final tersedia |
| UI | Halaman statis sudah scene; Theme Vector Flow tersimpan di `assets/ui/vector_flow_theme.tres` (bake: `tools/bake_ui_theme.gd`, penjaga drift di UI tests) | Rombak sisa halaman dinamis |
| Battle | Skeleton di scene; art hero/musuh = ActorSlot node (Sprite2D + AnimationPlayer) di `BattleScene.tscn`; animasi idle/attack/hurt/hit/break diauthor di `ActorSlot.tscn`; layout arena `@export` di `BattleArena` | Frame sprite (ayun senjata, pose kena) saat art final |
| Karakter field | Pemain: `AnimatedSprite2D` + `player_frames.tres`; portal: `AnimatedSprite2D` + `portal_frames.tres`; air: animated tile TileSet | Frame NPC/musuh dari art final |
| Sinematik | Timing/shot/subtitle dari `resources/cinematics/east_crystal_timing.tres`; timeline `AnimationPlayer` sudah dibaked ke `KristalTimur.tscn` (tools/bake_cinematic_timeline.gd, `--force` untuk rebake) dan runtime memakai yang authored, fallback generate dari `CinematicScript` | Animasi panel yang diauthor saat art sinematik final |
| HD-2D lighting/fog | `scenes/vfx/Atmosphere.tscn` di-instance WorldView; tint per wilayah dan kekuatan shader dari `resources/world/atmosphere_presets.tres` (editable) | Efek tambahan (particle/fog) saat ada art |
| Items, quest, dialogue | Selesai: `resources/legacy/*.tres` dibaca `LegacyContent`, JSON legacy jadi fallback/kontrak; penjaga struktural di `tests/data/run_legacy_content_tests.gd` | Tambah jenis resource saat kontrak dibuka |

Aturan tetap: runtime tidak boleh menimpa scene yang diedit manusia, dan tool
generasi harus meminta `--force`/persetujuan.
