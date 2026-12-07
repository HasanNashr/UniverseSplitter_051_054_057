# ART_STYLE.md - Vector Valley & turunannya

Panduan gaya visual untuk semua aset yang masuk ke proyek ini. Setiap aset baru
(sprite, tile, ikon, potret) harus lolos checklist di bagian akhir sebelum
diintegrasikan ke `game_wasm/src/assets.rs` atau `public/`.

## 1. Kanvas dan grid

- Ukuran dasar: tile dan sprite karakter 16x16 piksel.
- Layar permainan: 240x160 piksel (rasio Game Boy Advance).
- Skala tampilan hanya bilangan bulat (2x, 3x, 8x) dengan interpolasi NEAREST.
  Dilarang scaling fraksional atau filter bilinear.
- Semua aset raster disimpan sebagai PNG RGBA 8-bit.

## 2. Palet

Palet inti diambil dari aset yang sudah ada di `assets/aseprite/`.

Karakter dan outline:

| Warna | Hex | Pemakaian |
| :--- | :--- | :--- |
| Outline | `#1a1a2e` | Garis luar semua karakter |
| Kulit | `#f8d8a8` | Wajah dan tangan |
| Rambut | `#5a3a22` | Rambut dasar |
| Seragam | `#3860c8` | Tunic utama |
| Seragam gelap | `#283078` | Bayangan tunic |
| Scarf | `#d83840` | Aksen merah |
| Sepatu | `#303038` | Alas kaki |

Lingkungan:

| Warna | Hex | Pemakaian |
| :--- | :--- | :--- |
| Rumput | `#78c858` | Lantai luar dasar |
| Rumput gelap | `#58a840` / `#409040` | Bayangan rumput |
| Air | `#4088d0` | Permukaan air |
| Es | `#a8e0f8` | Lantai es |
| Tanah | `#e0c080` | Jalan tanah |
| Batu | `#686058` | Dinding dan reruntuhan |

Aturan pemakaian warna:
- Maksimal 3 tingkat nilai (gelap, dasar, terang) per material.
- Warna terang hanya untuk highlight, bukan area luas.
- Jangan memakai gradient halus; transisi dilakukan bertahap lewat dithering
  piksel atau bidang warna solid.

## 3. Bentuk dan bayangan

- Siluet harus terbaca pada 16x16 tanpa melihat warna: bentuk luar unik per
  jenis entitas (lihat `party_art::tests::four_silhouettes_are_distinct_even_without_color`).
- Outline 1 piksel di sekeliling karakter; objek lingkungan boleh tanpa outline.
- Sumber cahaya konsisten dari kiri atas: highlight di kiri atas, bayangan di
  kanan bawah.
- Bayangan karakter berupa elips gelap translusen di tanah, bukan kotak.
- Tanpa anti-aliasing. Semua tepi tajam dan berada di grid piksel.

## 4. Animasi dan metadata

- Karakter: 4 arah (bawah, atas, kiri, kanan; kanan dicerminkan dari kiri).
- Setiap arah minimal 2 frame langkah; frame lari memakai siklus lebih cepat
  (bob 2x), bukan sprite berbeda.
- Metadata animasi ditulis sebagai JSON di sebelah sprite sheet:

```json
{
  "image": "enemy_wisp.png",
  "frame_width": 16,
  "frame_height": 16,
  "animations": {
    "idle": { "frames": [0, 1], "fps": 6, "loop": true },
    "hurt": { "frames": [2], "fps": 1, "loop": false }
  }
}
```

- Urutan frame di sheet mengikuti urutan `animations.frames`, kiri ke kanan.

## 5. Penamaan dan struktur file

- Sumber dan generator: `assets/aseprite/` (`.aseprite`, `.py`, `.lua`).
- Hasil raster: `assets/aseprite/<entity>.png` (sheet) dan
  `assets/aseprite/<entity>.json` (metadata).
- Nama file: `snake_case`, `<entitas>_<varian>.png`, tanpa spasi dan tanpa huruf kapital.
- Kode hasil generate (`game_wasm/src/assets.rs`) tidak boleh diedit manual.

## 6. Spesifikasi ekspor

- PNG RGBA, tanpa margin transparan tambahan, latar transparan (bukan kotak hitam).
- Sprite sheet horizontal untuk frame animasi; jumlah frame = lebar / 16.
- Setelah ekspor, jalankan generator kode: `python assets/aseprite/gen_assets_rs.py`.
- Perbarui semua tabel yang diindeks oleh id tile/peta bila jumlah frame bertambah.

## 7. Checklist kualitas

Aset baru diterima bila semua jawaban "ya":

1. Ukuran kelipatan 16 dan tidak kabur saat diperbesar NEAREST.
2. Palet sesuai tabel di atas (atau penambahan tercatat di dokumen ini).
3. Siluet terbaca tanpa warna dan tanpa outline ganda.
4. Tidak ada piksel semi-transparan selain bayangan tanah.
5. Sudah dianalisis dengan alat visi (`vision_analyze`) dan hasilnya cocok
   dengan tujuan aset.
6. Metadata animasi sesuai dengan urutan frame di sheet.
7. Semua tes proyek lulus setelah aset diintegrasikan
   (`cargo test` di `game_wasm`, semua `tests/*.test.mjs`).
