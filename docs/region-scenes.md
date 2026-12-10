# Region scenes (entity placement)

Wilayah dunia boleh punya scene sendiri di `scenes/world/regions/`. Scene itu
menyimpan **penempatan entitas** sebagai node yang bisa dipilih dan digeser di
editor Godot, sementara aturan, collision, dialog, dan save tetap di script dan
kontrak legacy.

## Skema scene

Satu `Marker2D` per entitas, dikelompokkan per jenis:

```
Kampung (Node2D)
  NPCs (Node2D)
    npc_00-kampung-vektor_00-kakek-vektor (Marker2D)
      metadata/entity_kind = "npcs"
      metadata/entity_id   = "npc:00-kampung-vektor:00-kakek-vektor"
      metadata/entity_name = "Kakek Vektor"      (opsional, hanya keterbacaan)
  Signs / Chests / Portals / Gates / Enemies / Trainers / Plates
```

- `entity_kind` mengikuti nama koleksi di `data/legacy/v1/entities.json`
  (`npcs`, `signs`, `chests`, `portals`, `gates`, `enemies`, `trainers`,
  `plates`).
- `entity_id` adalah `stable_id` legacy yang sama. Nama node hanya kosmetik;
  binding memakai metadata.
- Posisi node adalah **titik pusat logis** entitas (titik yang dipakai
  interaksi lapangan):

| Jenis | Anchor node |
| --- | --- |
| NPC | `position + (8, 8)` |
| Sign, peti, plate | `tile * 16 + (8, 8)` |
| Portal | pusat `rect` |
| Gerbang | `(rect_px.x + w / 2, rect_px.y + h)` |
| Musuh | `center` |
| Trainer | `patrol.a + (8, 8)` |

## Cara kerja

- `scripts/world/region_layout.gd` memuat scene yang terdaftar di
  `REGION_SCENES` dan membaca metadata node menjadi anchor per
  `map -> kind -> stable_id`.
- `WorldDefs.set_region_layout()` me-resolve tiap record: bila ada marker,
  field yang dibaca konsumen digeser sebesar delta marker; bila tidak ada,
  record legacy dipakai apa adanya. Marker yang tidak digeser mengembalikan
  record asli tanpa perubahan (delta nol), jadi koordinat, collision, portal,
  dan tile NPC yang tidak konsisten tetap identik.
- `WorldView` dan `WorldController` sama-sama membaca lewat `WorldDefs`,
  sehingga tampilan, collision, interaksi, dan encounter tidak bisa berbeda.

## Menambah wilayah berikutnya

Kedelapan wilayah (map 0-7) sudah punya scene di `scenes/world/regions/` dan
terdaftar di `REGION_SCENES`. Untuk entitas baru atau wilayah lain:

1. Buat `scenes/world/regions/<Nama>.tscn` dengan marker untuk setiap entitas
   di map itu (posisi awal = anchor legacy).
2. Tambahkan satu baris di `REGION_SCENES` (`region_layout.gd`).
3. Jalankan `--editor --import --quit`, lalu
   `-s res://tests/world/run_region_layout_tests.gd` (round-trip identik untuk
   semua jenis dan peta) dan suite world/playthrough.

Terrain belum di-bake ke `TileMapLayer`: TileSet dibuat runtime dari atlas,
variasi baris memakai `hash(tile)`, air dianimasikan tiap frame, dan layer
di-clear setiap ganti peta. `maps.json` tetap satu-satunya sumber kebenaran
tile sampai ada keputusan eksplisit untuk memindahkannya.
