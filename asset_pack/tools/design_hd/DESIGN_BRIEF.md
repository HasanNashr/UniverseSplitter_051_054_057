# Brief Desain Environment HD (environment_hd)

Dokumen kerja untuk agen desain. Baca ini, `envlib.lua`, dan `REFERENCE_NOTES.md`
sebelum menggambar. Contoh skrip: `_example.lua`.

## Tujuan

Menambah banyak desain environment 32x32 untuk Vector Valley: properti wilayah,
dekorasi, dan isi interior yang konsisten dengan gaya pixel art yang sudah ada
(`asset_pack/environment/*_environment_sheet.png`). Setiap desain harus bisa
dibaca program: master `.aseprite` berlapis, sheet PNG horizontal, dan manifest
JSON yang dihasilkan otomatis.

## Batasan keras

- JANGAN memakai model pembuat gambar (ComfyUI, SDXL, AI image, atau sejenisnya).
  Semua piksel digambar tangan lewat skrip Lua, lalu dibangun dengan Aseprite CLI.
- Warna HANYA dari `asset_pack/art_direction/vector_valley.gpl`. envlib menolak
  token/warna di luar palet; validator memeriksa ulang piksel PNG.
- Jangan sentuh berkas di luar kepemilikan tema yang diberikan di tugas.
- Jangan `git commit`, jangan ubah `game_wasm/`, `public/`, `server/`, `tools/validate_env_pack.py`,
  `asset_pack/tools/design_hd/envlib.lua`, atau manifest tema lain.
- Asli: jangan menjiplak aset game lain. Referensi hanya untuk ide komposisi.

## Konvensi teknis

- Frame 32x32 piksel, sheet horizontal, satu frame per desain.
  Animasi didukung: `frames = { fn1, fn2 }` + `duration_ms`.
- Lima lapisan standar dibuat otomatis oleh `env.build`:
  `base`, `shade`, `highlight`, `detail`, `outline`.
- Latar transparan. Properti berdiri di dasar frame dengan bayangan kontak.
  Lantai interior boleh opak penuh (menutup seluruh 32x32).
- Nama item unik di SELURUH paket. Jika validator melaporkan bentrok, beri
  awalan tema (mis. `village_sumur_batu`).
- `.aseprite` = sumber yang bisa diedit; `_sheet.png` = hasil ekspor; manifest
  JSON dibuat envlib dari spesifikasi. Jangan mengedit manifest dengan tangan.

## Alur kerja tema

1. Tulis `asset_pack/tools/design_hd/<tema>.lua`:

```lua
local env = dofile("G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/tools/design_hd/envlib.lua")

env.build {
  theme = "<tema>",
  region = "<wilayah>",
  generator = "asset_pack/tools/design_hd/<tema>.lua",
  items = {
    { name = "nama_item", kind = "prop", solid_hint = true, note = "...",
      draw = function(g)
        local rnd = env.rnd(11)
        env.ellipse(g, 8, 28, 16, 3, "ink_soft")     -- bayangan kontak
        env.rect(g, 14, 16, 4, 12, "wood")
        env.outline(g, "ink")                        -- outline paling akhir
      end },
  },
}
```

2. Bangun (dari `G:/GameAlin/UniverseSplitter_051_054_057`):

```bash
"/g/SteamLibrary/steamapps/common/Aseprite/aseprite.exe" -b --script "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/tools/design_hd/<tema>.lua"
```

3. Validasi (wajib lulus sebelum lapor):

```bash
python tools/validate_env_pack.py --theme <tema> --deep
```

4. Jika gagal: baca pesan validator, perbaiki skrip, ulangi. Jangan menyerahkan
   hasil yang belum lulus.

## Aturan seni (wajib dipatuhi)

- Outline 1 piksel mengelilingi siluet, warna `ink` (#14151F) atau versi
  tergelap material. Tidak ada tepi tanpa outline.
- Satu arah cahaya untuk semua item: kiri-atas terang, kanan-bawah gelap.
  Gunakan 3-4 tone per material (mis. `grass_h`, `grass`, `grass_s`, `grass_d`).
- Klaster minimal 2 piksel berderet; piksel tunggal hanya untuk kilau/glint.
- Tanpa anti-aliasing, tanpa piksel semi-transparan (alfa hanya 0 atau 255),
  tanpa pillow shading, tanpa garis banding paralel.
- Siluet harus terbaca di skala 1x. Cek dengan `env.mirror` dan bayangkan
  bentuk hitamnya: jika tidak dikenali, bentuknya belum jelas.
- Properti organik (pohon, batu, jamur) memakai `env.blob`/`env.ellipse` dengan
  variasi acak deterministik, bukan persegi polos.
- Bangunan/struktur memakai garis tegas, atap bertingkat, jendela dan pintu
  kecil yang konsisten dengan tile rumah yang ada.
- Isi frame secara wajar: properti 35-85% area, jangan menyisakan ruang kosong
  besar. Item kecil (kerang, bunga) boleh lebih kecil tetapi tetap terbaca.
- 8-16 warna unik per item; gunakan ramp material yang sama antar item dalam
  satu tema agar set terasa satu dunia.
- Bayangan kontak 2-3 piksel tinggi (`ink_soft`) untuk semua benda yang berdiri.

## Tema dan item wajib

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

## Format laporan akhir

Ringkas: tema yang dibuat, path berkas, jumlah frame, perintah yang dijalankan,
dan keluaran validator terakhir (LULUS/GAGAL). Sebutkan item yang dilewati
atau diganti nama beserta alasannya.
