# WORLD_DESIGN_DOCUMENT.md

Desain dunia Vector Valley: struktur, peta, koneksi, dan niat desain.

## Prinsip

1. Dunia terhubung, bukan deretan layar terpisah. Tiap wilayah punya pintu
   masuk/keluar yang jelas dan bisa kembali.
2. Inti lama tidak dibongkar. Saat peta diperluas, isi lama ditempatkan di
   (0,0) dan dipertahankan; wilayah baru ditambahkan di sekitarnya.
3. Setiap region punya identitas visual dan mekanik sendiri.
4. Tidak ada wilayah besar yang kosong: perluasan harus berisi jalan,
   landmark, NPC, atau musuh.
5. Matematika vektor terintegrasi ke navigasi dan teka-teki, bukan kuis
   terpisah.

## Daftar peta

| # | Nama | Ukuran (petak) | Peran |
|---|---|---:|---|
| 0 | Kampung Vektor | 64x48 | Kampung awal, hub, NPC, penginapan, alun-alun |
| 1 | Hutan Titik | 160x160 | Wilayah liar pertama, gerbang kunci, peti Kunci Danau |
| 2 | Danau Titik | 96x96 | Lantai es, teka-teki peti + lempeng batu |
| 3 | Gua Proyeksi | 96x96 | Gua, lorong angin, Penjaga Kristal |
| 4 | Reruntuhan Resonansi | 96x96 | Ruang batu, saluran air, relik, penjaga |
| 5 | Menara Prisma | 96x96 | Menara, gerbang vektor, bos Prisma |
| 6 | Pasar Titik | 96x96 | Kota pasar, pedagang, penginapan |
| 7 | Pelabuhan Titik | 96x96 | Dermaga, juru catat, teluk tersegel, misi sampingan |

Skala mengikuti tabel master prompt: hutan 160-256 petak, dungeon 96-128,
kampung besar 96+. Target yang lebih besar lagi (256+) menunggu rendering
per chunk.

## Graf koneksi

```
Kampung(0) <-> Hutan(1) <-> Danau(2) <-> Gua(3) <-> Reruntuhan(4) <-> Menara(5)
                              |
                            Pasar(6) <-> Pelabuhan(7)
```

Semua portal dua arah. Detail koordinat ada di `world.rs` (static *_PORTALS)
dan versi mesinnya di `WORLD_MAP_GRAPH.json`.

## Identitas region

- Kampung Vektor: rumah, pasar, alun-alun, kolam, kebun. Aman, penuh NPC.
- Hutan Titik: pohon rapat, jalan tanah berkelok, kolam, padang bunga,
  reruntuhan kecil. Musuh slime. Gerbang berkunci.
- Danau Titik: es dan air, pulau, jembatan es, gelagah. Lantai es membuat
  pemain meluncur (momentum). Musuh wisp.
- Gua Proyeksi: dinding batu, ruang cavern, kristal, kolam bawah tanah,
  zona angin. Musuh bat.
- Reruntuhan Resonansi: ruang-ruang batu dan lorong, saluran air, pilar.
  Lorong angin mendorong pemain ke timur lalu es membuatnya meluncur.
- Menara Prisma: aula melingkar, cermin prisma, gerbang vektor (teka-teki
  resultan). Bos Prisma.
- Pasar Titik: alun-alun lapak, pedagang, penginapan, air mancur penyembuh.
- Pelabuhan Titik: dermaga kayu, teluk, mercusuar, juru catat yang membuka
  gerbang teluk tersegel.

## Progresi

1. Kampung -> Hutan: ambil Kunci Danau dari peti, buka gerbang timur.
2. Hutan -> Danau: dorong peti ke lempeng batu untuk membuka gerbang.
3. Danau -> Gua -> Reruntuhan -> Menara: kristal, relik, gerbang vektor,
   bos Prisma.
4. Cabang Pasar -> Pelabuhan: misi sampingan Gema yang Hilang dan gerbang
   teluk yang membutuhkan empat bukti.

## Aturan perluasan

- Gunakan `tools/expand_maps.py`: inti lama dilindungi, bukaan disambung ke
  jaringan jalan, pratinjau ASCII sebelum `--apply`.
- Setelah mengubah peta: `python tools/validate_maps.py` lalu `cargo test`.
- Entitas baru harus terjangkau dari spawn (validator memeriksa).
- Jangan menaruh musuh baru di tengah rute yang dipakai tes walk.

## Konten edukatif

- `linalg.rs`: dot, norm, normalize, project_onto, slide_along_wall,
  trainer_can_see.
- Gerbang Vektor di Menara Prisma: resultan tiga vektor (4, 5).
- Misi Arus di Pelabuhan: hasil kali titik.
- Navigasi, tabrakan, dan kerucut pandang pengawas memakai vektor sungguhan.
