# ASSET_STANDARDS.md

Standar aset Vector Valley.

## Format dan ukuran

| Aset | Sumber | Catatan |
|---|---|---|
| Sprite karakter | 32x32 per frame | 4 frame: bawah, atas, kiri, kanan |
| Tile | 32x32 per tile | 12 tile (0..=11) |
| Framebuffer | 480x320 RGBA | 2x tata letak logis 240x160 |
| Petak logis | 16x16 | Semua koordinat permainan |

Nilai emas disimpan sebagai `0xAARRGGBB` di `game_wasm/src/assets.rs`.

## Aturan 32px

1. Grid genap `(2x, 2y)` harus identik dengan desain 16px lama. Tes berjalan
   pada `SCALE=1` dan mengambil sampel tiap piksel ke-2; ini menjaga 132 tes
   piksel tetap bermakna.
2. Detail baru hanya di piksel ganjil.
3. Alpha harus biner 0 atau 255.
4. Jangan mencampur warna yang menjadi kunci `remap` runtime
   (`0xffd83840`, `0xffa02030`) pada piksel ganjil.
5. Jangan pernah mengedit `assets.rs` dengan tangan.

## Pipeline

```bash
python assets/aseprite/redraw_assets.py   # PNG 32px dari master 16px + refine
python assets/aseprite/gen_assets_rs.py    # PNG -> assets.rs
python tools/import_asset_pack.py          # lembar asset_pack -> assets_pack.rs
cd game_wasm && cargo test
```

Paket aset baru (`asset_pack/`) sudah dipakai penuh: karakter pemain dan empat
NPC, tileset per wilayah, properti lingkungan, dan lima efek animasi lewat
`assets_pack.rs` (dibangkitkan `tools/import_asset_pack.py`) serta modul
`tiles_gfx.rs`, `props_gfx.rs`, dan `effects_gfx.rs`. Sprite pertarungan masih
memakai art lama.

Sumber editable: `assets/aseprite/*.aseprite` (32px, satu layer datar saat
ini). PNG adalah hasil generate dan ikut di-commit.

## Palet dan gaya

- Outline gelap konsisten (`#1a1a2e`).
- Shading dua nada per material; aksen terang untuk mata/kilau.
- Palet dasar hangat ala GBA; grading per wilayah dilakukan saat render
  (`grade()` di `gfx.rs`), bukan di aset.
- Warna kunci desain: rambut/topi merah `#d83840`/`#a02030` (di-remap untuk
  NPC dan variasi party), celana biru `#3860c8`, kulit `#f8d8a8`.

## Penamaan

- `player.png`, `trainer.png`, `tiles.png` di `assets/aseprite/`.
- Konstanta Rust: `PLAYER`, `TRAINER`, `TILES`.
- Tile mengikuti urutan tetap di komentar `world.rs` dan `ART_DIRECTION.md`.

## Lisensi dan atribusi

- Pixel art dibuat sendiri di pipeline Aseprite/Python proyek.
- Musik dan ambience disintesis di `public/audio.mjs`.
- Tidak boleh memasukkan aset dari game referensi (Octopath, Sea of Stars,
  dll). Aset pihak ketiga harus CC0/public-domain atau berlisensi jelas,
  dengan sumber dan atribusi dicatat di dokumen ini dan layar kredit.

## Verifikasi aset

- `python tools/validate_maps.py` memastikan setiap tile punya sprite.
- Cek visual memakai tangkapan layar/piksel di browser; tes Rust tidak
  mencakup jalur 2x.
