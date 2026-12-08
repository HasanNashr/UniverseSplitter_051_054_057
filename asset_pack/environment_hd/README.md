# Environment HD - paket desain environment 32x32

64 desain environment orisinal untuk Vector Valley, dibuat seluruhnya lewat
Aseprite CLI (skrip Lua, tanpa model pembuat gambar). Setiap desain berukuran
32x32 piksel dan memakai palet tunggal `asset_pack/art_direction/vector_valley.gpl`.

## Isi (8 tema x 8 item)

| Tema | Wilayah | Item |
|---|---|---|
| ruins | Reruntuhan Resonansi | pilar_rusak, lengkungan_batu, dinding_terukir, tumpukan_reruntuhan, patung_kepala, altar_berlumut, akar_menjalar, kristal_pecah |
| tower | Menara Prisma | lantai_prisma, tangga_spiral, rak_gulungan, pilar_kristal, jendela_bulat, meja_astral, lilin_gantung, piringan_energi |
| market | Pasar Titik | lapak_buah, lapak_kain, gerobak, tong_rempah, lampu_gantung, papan_harga, kotak_kayu, sumur_kecil |
| harbor | Pelabuhan Titik | dermaga_rusak, perahu_kecil, jaring_ikan, jangkar, tong_ikan, tiang_tambat, mercusuar_kecil, kerang_raksasa |
| interior | Interior rumah/kedai | lantai_papan, karpet_tenun, meja_kursi, rak_buku, tempat_tidur, perapian, peti_penyimpanan, pot_tanaman |
| village_props | Kampung Vektor | sumur_batu, lampu_jalan, pagar_kayu, taman_bunga, papan_penunjuk, bangku, keranjang, tiang_bendera |
| forest_props | Hutan Titik | kanopi_rapat, pohon_tumbang, jamur_koloni, semak_beri, batu_besar, sarang_burung, kolam_hutan, papan_jalan_hutan |
| lake_props | Danau Titik | dermaga_kecil, sampan_tambat, jaring_terpasang, teratai_koloni, gelagah_tepi, batu_tepian_besar, kerang_air, riak_air |

## Struktur berkas

```
asset_pack/environment_hd/
  preview_all.png                  pratinjau gabungan (3x, tanpa AI)
  validation_report.json          hasil validator terakhir
  <tema>/
    <tema>_environment.aseprite    master berlapis (sumber yang bisa diedit)
    <tema>_environment_sheet.png   sheet horizontal 256x32 (8 frame 32x32)
    <tema>_manifest.json          metadata: item, tag, durasi, warna, path
asset_pack/tools/design_hd/
  envlib.lua                      pustaka gambar bersama
  <tema>.lua                      generator tiap tema
  DESIGN_BRIEF.md                 aturan desain dan tugas tema
  REFERENCE_NOTES.md              catatan referensi (bukan sumber aset)
tools/validate_env_pack.py        validator paket
tools/make_env_preview.py         pembuat pratinjau
```

Setiap aset memiliki lima lapisan Aseprite: `base`, `shade`, `highlight`,
`detail`, `outline`. Satu tag per item, satu frame per item (animasi didukung
lewat `frames = { fn1, fn2 }` di envlib).

## Membangun ulang

```bash
cd /g/GameAlin/UniverseSplitter_051_054_057
for t in ruins tower market harbor interior village_props forest_props lake_props; do
  "/g/SteamLibrary/steamapps/common/Aseprite/aseprite.exe" -b --script "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/tools/design_hd/$t.lua"
done
```

## Validasi

```bash
python tools/validate_env_pack.py --deep     # semua tema + buka master lewat Aseprite
python tools/make_env_preview.py             # perbarui preview_all.png
```

Validator memeriksa: berkas lengkap, sheet 32 px x kelipatan 32, jumlah frame
cocok manifest, semua piksel opak ada di palet GPL, tidak ada frame kosong,
rentang tag menutup semua frame, nama item unik lintas tema, dan pada `--deep`
master .aseprite terbuka di Aseprite CLI, lapisan/tag sesuai manifest, serta
ekspor ulang menghasilkan sheet dengan ukuran sama.

## Integrasi ke game

Tujuh tema sudah diterapkan ke engine (tema `interior` menunggu peta interior):

| Peta (indeks) | Konstanta | Dicampur dengan |
|---|---|---|
| Kampung Vektor (0) | ENV_VILLAGE_PROPS | ENV_VILLAGE, PROPS_BUILDINGS, PROPS_VEGETATION, PROPS_DECORATIONS |
| Hutan Titik (1) | ENV_FOREST_PROPS | ENV_FOREST, PROPS_VEGETATION |
| Danau Titik (2) | ENV_LAKE_PROPS | ENV_LAKE |
| Gua Proyeksi (3) | - | ENV_CAVE, PROPS_DECORATIONS |
| Reruntuhan Resonansi (4) | ENV_RUINS | PROPS_DECORATIONS |
| Menara Prisma (5) | ENV_TOWER | PROPS_FURNITURE |
| Pasar Titik (6) | ENV_MARKET | PROPS_BUILDINGS, PROPS_DECORATIONS |
| Pelabuhan Titik (7) | ENV_HARBOR | PROPS_BUILDINGS, PROPS_DECORATIONS |

Entri ada di daftar `SHEETS` pada `tools/import_asset_pack.py`, pemetaan per peta
di `game_wasm/src/props_gfx.rs` (`prop_frame`). Untuk tema lain (mis. interior),
tambahkan entri yang sama lalu pakai konstanta barunya di `prop_frame` atau
`game_wasm/src/tiles_gfx.rs`.

## Aturan seni

Lihat `asset_pack/tools/design_hd/DESIGN_BRIEF.md`. Ringkas: outline 1 px,
cahaya dari kiri-atas, 3-4 tone per material, klaster minimal 2 px, tanpa
anti-aliasing atau piksel semi-transparan, latar transparan untuk properti
(bayangan kontak 2-3 px), lantai interior opak penuh.
