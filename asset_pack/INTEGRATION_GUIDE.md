# INTEGRATION_GUIDE - untuk agen pemrograman

Panduan memakai asset pack di `asset_pack/` ke dalam game. **Semua perubahan kode
dikerjakan oleh agen pemrograman**; paket ini hanya berisi aset, sumber
Aseprite, dan dokumen. Tidak ada berkas Rust/JS/HTML/CSS/konfigurasi yang
disentuh oleh produksi aset ini.

## 1. Isi paket

- 18 master `.aseprite` berlapis + lembar PNG di `asset_pack/` (lihat
  `ASSET_MANIFEST.md` untuk tabel lengkap).
- 5 karakter: pemain + 4 NPC (kepala desa, pedagang, penjaga, anak).
- 4 tileset lingkungan: kampung, hutan, danau, gua.
- 4 lembar properti: bangunan, vegetasi, perabot, dekorasi.
- 5 efek animasi: air, rumput bergoyang, lentera berkedip, kilau kristal, daun jatuh.

## 2. Aset lama yang digantikan

| Slot lama | Berkas lama | Pengganti |
|---|---|---|
| `assets::PLAYER[[u32;1024];4]` | `assets/aseprite/player.aseprite` | `characters/player/player_overworld.aseprite` |
| `assets::TRAINER[[u32;1024];4]` | `assets/aseprite/trainer.aseprite` | `characters/npcs/guard/npc_guard.aseprite` (opsional) |
| NPC varian remap | sprite PLAYER + `gfx::remap` | 4 NPC baru: elder, merchant, guard, kid |
| `assets::TILES[[u32;1024];12]` | `assets/aseprite/tiles.aseprite` | `tilesets/<wilayah>/*_tileset.aseprite` |
| Properti prosedural di `lib.rs` | kode `draw_structures` dll. | `props/buildings|vegetation|furniture|decorations` |

## 3. Susunan spritesheet

Setiap `.aseprite` adalah deretan frame `32x32` (satu frame = satu sel), dan
setiap frame punya 5 lapisan: `base`, `shade`, `highlight`, `detail`, `outline`
(bawah ke atas). Lembar PNG `<nama>_sheet.png` = gabungan horizontal semua
frame, kiri ke kanan, tanpa padding: `x = (indeks frame) * 32`.

- Asal sprite (origin/anchor): (0,0) kiri atas sel; kaki karakter berada di
  baris 29-30 sehingga sejajar dasar sel 16x16 logis.
- Urutan frame tiap animasi ada di `ASSET_MANIFEST.md` (tag + rentang frame).
  Contoh pemain: `idle_down` 1-2, `walk_down` 3-6, `idle_up` 7-8, `walk_up` 9-12,
  `idle_left` 13-14, `walk_left` 15-18, `idle_right` 19-20, `walk_right` 21-24.
- Durasi per frame tersimpan di dalam `.aseprite` dan di `plan.json` tiap
  folder build.

## 4. Ukuran petak

- Tetap 32x32 piksel aset = 16x16 logis, cocok dengan `SPRITE = 32`,
  `CELL = 16`, `R = SPRITE/CELL = 2` di `gfx.rs`.
- Jangan ubah `SCALE`/resolusi: aset ini dibuat untuk framebuffer 480x320
  yang sudah ada.
- Tileset baru berisi lebih banyak petak daripada 12 petak lama
  (kampung 16, hutan/danau/gua 12). Memakai semuanya berarti memperluas
  `assets::TILES` dan menaikkan rentang validasi dari `0..=11`.

## 5. Perubahan kode yang dibutuhkan (dikerjakan agen pemrograman)

1. `game_wasm/src/assets.rs` - ganti isi array `PLAYER`, `TRAINER`, `TILES`
   dengan hasil konversi dari lembar PNG baru (generator yang ada:
   `assets/aseprite/gen_assets_rs.py`, atau tulis generator baru yang
   membaca `_sheet.png` + `plan.json`). Jumlah elemen `TILES` boleh lebih dari 12
   selama semua indeks peta diperbarui.
2. `game_wasm/src/gfx.rs`
   - `player_walk` sekarang menggambar strip kaki dari pola teks 16px yang
     ditulis tangan (baris 13 ke bawah). Dengan spritesheet 4 frame per arah,
     ganti logika ini menjadi pemilihan frame dari tag `walk_down/up/left/right`.
   - `remap()` memetakan warna kunci `0xffd83840` (scarf merah) dan
     `0xffa02030`. Kedua warna itu tetap ada di palet baru (indeks `red` dan
     `red_s`), jadi varian NPC lama tetap bekerja; tetapi NPC baru punya palet sendiri.
   - `sample()` mengambil setiap piksel ke-2 saat `SCALE = 1`. Karena desain baru
     bukan sekadar perbesaran desain 16px lama, grid genap **tidak** identik lagi.
     Tes yang mengunci nilai piksel lama perlu diperbarui (lihat bagian 7).
3. `game_wasm/src/world.rs` + `tools/validate_maps.py` - rentang indeks tile
   `0..=11` dan tabel solid (`is_solid`) harus mengikuti tileset baru.
4. `game_wasm/src/lib.rs` - `draw_npc_details` dan pemilihan varian NPC bisa
   diganti dengan sprite NPC khusus; animasi idle/jalan perlu pemilihan frame
   berbasis waktu seperti pemain.
5. `public/` - tidak ada aset UI yang berubah di paket ini.

## 6. Yang tidak bisa dilakukan hanya dengan aset

- Cahaya aditif (lentera menyala, kristal bersinar) butuh blending di renderer;
  saat ini warna glow digambar solid.
- Partikel ber-alpha butuh dukungan alpha di `put()`; aset partikel memakai
  warna solid.
- Bayangan karakter tetap elips prosedural dari `gfx::shadow`.

## 7. Tes yang perlu diperiksa setelah integrasi

`cd game_wasm && cargo test` lalu `node --test "tests/"*.test.mjs`:

- `themed_tiles_render_every_asset_frame`
- `regions_recolor_the_same_tiles`
- `every_map_tile_has_pixel_art`
- `environment_polish_is_deterministic_and_distinct_from_plain_tiles`
- tes piksel pemain/pesta di `lib.rs` dan `party_art.rs` yang membandingkan warna tetap.

`python tools/validate_maps.py` harus tetap lulus 8/8 selama indeks tile baru
ikut didaftarkan.

## 8. Cara membangun ulang aset

```bash
cd G:/GameAlin/UniverseSplitter_051_054_057
python asset_pack/tools/art_characters.py   # karakter + NPC
python asset_pack/tools/art_tiles.py        # 4 tileset
python asset_pack/tools/art_props.py        # properti + efek
python asset_pack/tools/assemble.py         # tulis build/assemble.lua
"/g/SteamLibrary/steamapps/common/Aseprite/Aseprite.exe" -b --script asset_pack/build/assemble.lua
python asset_pack/tools/make_docs.py        # perbarui manifest
python asset_pack/tools/make_previews.py    # sebelum/sesudah
```

Palet master ada di `asset_pack/art_direction/vector_valley.gpl` (82 warna).

## 9. Checklist integrasi

- [ ] Salinan `.aseprite` lama tidak ditimpa sebelum pengganti diverifikasi.
- [ ] `cargo test` dan tes JS lulus (atau asersi piksel lama diperbarui dengan alasan jelas).
- [ ] Buffer WASM di browser 480x320x4 = 614.400 bita terisi penuh.
- [ ] Tidak ada tile indeks di luar rentang baru di kedelapan peta.
- [ ] `prefers-reduced-motion` tetap membekukan animasi lingkungan.
