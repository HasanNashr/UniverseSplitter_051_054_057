# MAP_ARCHITECTURE.md

Arsitektur peta dan renderer Vector Valley.

## Model data

`MapDef` di `game_wasm/src/world.rs`:

```rust
pub struct MapDef {
    pub name: &'static str,
    pub w: usize,                    // lebar petak
    pub h: usize,                    // tinggi petak
    pub grid: &'static [&'static [u8]], // baris tile, panjang = w, jumlah = h
    pub spawn: (f32, f32),           // titik masuk default (piksel)
    pub npcs: &'static [NpcDef],
    pub trainers: &'static [TrainerDef],
    pub portals: &'static [Portal],
    pub signs: &'static [SignDef],
    pub chests: &'static [ChestDef],
    pub crates: &'static [CrateDef],
    pub plates: &'static [PlateDef],
    pub gates: &'static [GateDef],
    pub enemies: &'static [EnemyDef],
}
```

Grid berupa slice baris (bukan JSON runtime) supaya `static MAPS` tetap
konstanta tanpa parser tambahan di WASM.

## Sistem koordinat

- Tile: 16x16 px logis.
- Dunia: piksel logis (`px = tile * 16`).
- Layar: jendela kamera 240x160 logis.
- Framebuffer fisik: 480x320 (`SCALE = if cfg!(test) { 1 } else { 2 }`).

## Render (overworld)

```
render()
  render_world()          -> world_buf (ukuran peta, fisik 2x)
  blit_camera_view()      -> buffer layar (jendela 480x320)
  render_screen_overlay() -> atmosfer, kilat, bingkai deteksi, HUD
```

Kamera menyimpan `cam_x/cam_y` dalam koordinat logis, mengikuti pemain dengan
lerp 0.18, dibatasi tepi peta, dan di-snap saat `load_map`. Culling memakai
`visible_tile_range`.

Dua buffer dipilih karena ratusan titik gambar menempel ke buffer layar dan
UI pertarungan memakai koordinat layar tetap; dengan satu buffer kamera,
setiap titik harus diberi offset.

## Memori

`world_buf` = `(w*16*SCALE) * (h*16*SCALE) * 4` bita.

| Peta | Ukuran | world_buf (2x) |
|---|---:|---:|
| Kampung 64x48 | 1024x768 | ~12,6 MB |
| Hutan 160x160 | 2560x2560 | ~104 MB |
| Enam peta 96x96 | 1536x1536 | ~37,7 MB |

Terverifikasi di browser: memori WASM ~150 MB saat hutan 160x160 dimuat.
Target lebih besar (256x256, 512x512) membutuhkan rendering per chunk agar
tidak mengalokasikan seluruh peta sekaligus.

## Perluasan peta

`tools/expand_maps.py`:

1. Membaca grid lama dari `world.rs`.
2. Menempelkannya di (0,0) dan melindungi selnya.
3. Menggambar wilayah baru per region (hanya di luar inti).
4. Membuka pintu masuk di tepi inti dan menyambung ke jaringan jalan.
5. Memperbaiki komponen wilayah baru yang terputus.
6. Menulis kembali grid + `w`/`h`.

Mode: pratinjau ASCII (default), `--zoom N`, `--map N`, `--apply`, dan
`--base-rev <git-rev>` untuk regenerate dari revisi lama.

## Validasi

`tools/validate_maps.py` (8/8 lulus) memeriksa:

- Grid: panjang baris = w, jumlah baris = h, tile 0..=11.
- Spawn: di dalam peta, non-solid.
- Portal: target valid, spawn tujuan valid, rect valid, terjangkau.
- NPC, pengawas (p1/p2), musuh: non-solid dan terjangkau dari spawn (BFS).
- Duplikat entitas.

## Aturan yang tidak boleh dilanggar

- Tile solid hanya 1 (pohon/dinding) dan 6 (air), plus gerbang tertutup.
- Rentang tile resmi 0..=11.
- Inti lama di (0,0) tidak boleh digeser atau dihapus.
- Entitas baru: musuh/pengawas baru di AKHIR array (bitmask simpanan lama).
- Setelah mengubah peta: validator, `cargo test`, dan rebuild WASM.
