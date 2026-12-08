# Catatan Referensi Desain Environment

Hasil pencarian singkat (Desember 2026). Hanya untuk ide komposisi dan
kelengkapan kategori; semua aset yang dibuat harus orisinal.

## Konvensi umum paket 32x32 top-down RPG

- Satu grid 32x32 untuk terrain, properti, dan furnitur; sprite karakter
  biasanya 32x32 atau 32x48 dengan pivot di tengah bawah.
- Outline 1 piksel, cahaya dari kiri-atas, 3-4 tone per material, tanpa
  anti-aliasing dan tanpa piksel semi-transparan di tepi.
- Lantai/dinding bersifat opak penuh; properti transparan dengan bayangan kontak
  kecil di bawahnya.
- Atlas disertai metadata JSON (nama, posisi, ukuran, lapisan, kotak tabrakan),
  bukan hanya PNG. Kita memakai manifest per tema dengan pola yang sama.
- Palet dibatasi (40-64 warna) dan dipakai konsisten lintas set; ramp hue-shift
  (bayangan ke arah biru, sorotan ke arah oranye) terasa lebih hidup daripada
  ramp kecerahan murni.
- Tileset dibuat dari mockup utuh dahulu, baru dipotong; properti lepas
  dikelompokkan per kategori (vegetasi, bangunan, dekorasi, furnitur).

## Kategori properti yang lazim per tema

- Hutan: pohon beberapa varian, tunggul, jamur, semak, akar, batu berlumut,
  sarang burung, kolam kecil, papan penunjuk.
- Danau/pelabuhan: dermaga modular, perahu, jaring, tiang tambat, jangkar, tong,
  kerang, gelagah, teratai, riak air, batu tepian.
- Reruntuhan/menara: pilar rusak, lengkungan, dinding terukir, altar, patung,
  pecahan kristal, akar menjalar, piringan energi, rak gulungan.
- Pasar/kampung: lapak, gerobak, tong, lampu gantung, papan harga, sumur, bangku,
  pagar, taman bunga, keranjang, tiang bendera.
- Interior: lantai papan/ubin, karpet, meja-kursi, rak buku, tempat tidur,
  perapian, peti, pot tanaman.

## Tautan referensi (bukan sumber aset)

- https://riekahq.itch.io/hex-overworld-tileset - 32x32 overworld: 17 terrain,
  fitur peta (kota, menara, reruntuhan, pelabuhan, mercusuar).
- https://bubbabba.itch.io/the-lot-all-packs - katalog besar 32x32: harbor &
  fish market, jungle ruins, modern interiors.
- https://stonebit-studio.itch.io/tavern-shop-interior-3232 - interior kedai:
  132 sprite 32x32, outline 1px, cahaya kiri-atas, lantai seamless, atlas JSON.
- https://andbri.itch.io/medieval-town-interiors-32x32 - interior kota abad
  pertengahan, 85 furnitur lepas, JSON per ruangan (pintu, lantai, tabrakan).
- https://harning.itch.io/pixel-city-interiors - lantai/dinding auto-tile 32x32
  plus furnitur 64x64 dan item kecil 32x32.
- https://chuckyassets.itch.io/pumpkin-manor - 205 sprite 32x32, satu palet
  40 warna, JSON per sheet.

## Yang diterapkan di paket ini

- Frame 32x32, sheet horizontal, lima lapisan Aseprite (base/shade/highlight/
  detail/outline), tag per item, manifest JSON per tema.
- Palet tunggal dari `vector_valley.gpl` untuk semua tema.
- Validator memeriksa dimensi, palet, frame kosong, rentang tag, duplikat nama,
  dan (mode --deep) membuka master lewat Aseprite CLI serta mengekspor ulang.
