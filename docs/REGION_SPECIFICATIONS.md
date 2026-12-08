# REGION_SPECIFICATIONS.md

Spesifikasi ringkas tiap wilayah. Angka pasti ada di `world.rs`; dokumen ini
menjelaskan maksud desainnya.

## 0 Kampung Vektor (village, 64x48)

- Tema: kampung awal yang aman, hub ekonomi dan cerita.
- Tokoh: Kakek Vektor, Anak Vektor, Penginapan Vektor, Penjaga Gerbang,
  Petani Kebun, Ibu Pasar, Anak Alun, Tukang Kayu, Musafir, Pengelola Kolam.
- Fitur: pasar, alun-alun, kolam, kebun, penginapan (istirahat), gerbang
  selatan ke hutan.
- Musuh: tidak ada.
- Landmark: rumah besar Kakek, pasar timur laut, kolam tenggara.

## 1 Hutan Titik (forest, 160x160)

- Tema: hutan liar pertama, tempat belajar tabrakan, kerucut pandang
  pengawas, dan dorongan peti.
- Tokoh: Penebang Rimba, Pengembara Daun; pengawas patroli (3).
- Fitur: peti Kunci Danau, gerbang timur berkunci, portal kembali ke kampung
  di utara, portal ke danau di timur.
- Musuh: slime (5).
- Landmark: kolam tua, padang bunga, reruntuhan batu kecil.

## 2 Danau Titik (lake, 96x96)

- Tema: es dan air; mekanik momentum di lantai es.
- Tokoh: Nelayan Es; pengawas (2).
- Fitur: peti dorong + lempeng batu untuk gerbang, portal ke hutan (barat),
  gua (timur), pasar (selatan).
- Musuh: wisp (5).
- Landmark: pulau es, jembatan es, gelagah pesisir.

## 3 Gua Proyeksi (cave, 96x96)

- Tema: gua gelap dengan cahaya mengikuti pemain, zona angin.
- Tokoh: Penjaga Kristal (akhir cerita), Penambang Hilang; pengawas (2).
- Fitur: portal ke danau (barat) dan reruntuhan (timur); kristal di dinding.
- Musuh: bat (5).
- Landmark: ruang kristal, kolam bawah tanah.

## 4 Reruntuhan Resonansi (ruins, 96x96)

- Tema: dungeon batu; lorong angin + es + batu berhenti sebagai teka-teki.
- Tokoh: Juru Gema, Arkeolog Gema; pengawas (1).
- Fitur: relik di peti utara, saluran air, portal ke gua (barat) dan menara
  (timur).
- Musuh: penjaga diam (2), penjaga jelajah (2).
- Landmark: prasasti berlumut, lorong angin tengah.

## 5 Menara Prisma (tower, 96x96)

- Tema: menara cermin; gerbang vektor (resultan tiga vektor) dan bos Prisma.
- Tokoh: Murid Prisma; pengawas (1).
- Fitur: buku tamu, papan teka-teki, gerbang id 3, portal ke reruntuhan.
- Musuh: penjaga prisma (3).
- Landmark: aula prisma, taman cermin.

## 6 Pasar Titik (market, 96x96)

- Tema: kota dagang; pedagang, penginapan, air mancur penyembuh.
- Tokoh: Penginapan Pasar, Pedagang Titik, Anak Pasar, Musafir, Pedagang
  Kain, Penjual Rempah.
- Fitur: portal ke danau (utara) dan pelabuhan (selatan), peti kenang-kenangan.
- Musuh: tidak ada.

## 7 Pelabuhan Titik (harbor, 96x96)

- Tema: dermaga dan teluk; juru catat, gerbang teluk tersegel, misi sampingan.
- Tokoh: Penginapan Pelabuhan, Nelayan Tua, Juru Catat, Anak Dermaga,
  Kapten Perahu, Penjaga Mercusuar, Juru Peta Laut, Syabandar.
- Fitur: gerbang id 1 (butuh restu juru catat), peti kerang, Gema Karang di
  teluk tersegel.
- Musuh: penjaga pelabuhan (1), Gema Karang (mini-bos).
- Landmark: mercusuar, dermaga panjang.
