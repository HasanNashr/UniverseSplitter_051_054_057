# ART_DIRECTION - Vector Valley HD Asset Pack

Sistem desain yang dipakai semua aset di paket ini. Ukuran, warna, dan aturan
bayangan di sini konsisten dengan `ART_STYLE.md` dan `docs/hd2d/ART_DIRECTION.md`
di repo, tetapi dirinci untuk produksi spritesheet 32px.

## 1. Identitas

Fantasi JRPG hangat: malam berbintang, lentera emas, batu tua, hutan rimbun.
Referensi rasa: Octopath Traveler II, Eastward, Sea of Stars, Minish Cap,
CrossCode. Tidak ada karya pihak ketiga yang disalin; seluruh aset digambar
dari nol untuk proyek ini.

## 2. Kepadatan piksel dan sel

- Sel standar 32x32 piksel aset = 16x16 logis. Semua karakter, properti,
  petak, dan efek memakai sel yang sama.
- Satu petak peta logis = 16x16; aset 32px dipetakan ke satu petak.
- Skala tampilan hanya bilangan bulat (NEAREST). Tanpa anti-aliasing.
- Semua lembar disusun horizontal tanpa padding: `x = frame * 32`.

## 3. Proporsi karakter

- Chibi "kepala besar": tinggi total 26-30 px dalam sel 32.
- Kepala 14 px lebar dan 12 px tinggi (termasuk rambut), menempati ~40% tinggi.
- Tubuh 12 px lebar; kaki menempati 5-6 px bawah; kaki mendarat di baris 29-30
  supaya sejajar dasar sel.
- NPC dibedakan lewat proporsi, bukan hanya warna: penjaga lebih lebar dan
  berhelm, kepala desa membungkuk dan berjubah, pedagang berskirt, anak
  setinggi ~20 px.

## 4. Palet

82 warna unik (`art_direction/vector_valley.gpl`), disusun sebagai ramp tiga
tingkat per material: `nama`, `nama_s` (bayangan), `nama_h` (highlight).

Contoh ramp inti:

| Material | Terang | Dasar | Gelap |
|---|---|---|---|
| Kulit | `#FFE9C4` | `#F6D6A8` | `#D9AE7C` |
| Rambut | `#8A5F38` | `#5A3A22` | `#3C2616` |
| Tunic biru | `#6E9AFF` | `#3A64D0` | `#27408C` |
| Syal merah | `#FF7A6E` | `#D83840` | `#A02030` |
| Rumput | `#AEE86E` | `#78C858` | `#58A840` |
| Air | `#8ED0FF` | `#4A90D8` | `#2E62A8` |
| Batu | `#C8C0B2` | `#948A7C` | `#686058` |
| Lumpur | `#F0DCA0` | `#E0C080` | `#BC9858` |

Aturan: maksimal tiga tingkat nilai per material; warna `_h` hanya untuk bidang
kecil; transisi memakai dithering piksel, bukan gradien halus.

## 5. Garis dan siluet

- Outline 1 px warna `ink #14151F` untuk karakter dan properti; petak terrain
  penuh boleh tanpa outline.
- Siluet harus terbaca tanpa warna. Objek lingkungan dibuat dengan skala dan
  bentuk berbeda (pohon besar vs kecil, pinus vs musim gugur).
- Tidak ada outline ganda dan tidak ada "lubang" outline.

## 6. Cahaya dan bayangan

- Sumber cahaya tetap dari kiri atas.
- Tepi kiri-atas memakai warna `_h`; tepi kanan-bawah memakai `_s`; sudut
  tergelap memakai `_d`.
- Bayangan karakter adalah elips translusen prosedural dari engine, bukan
  bagian dari sprite.
- Material punya warna bayangan yang berbeda (kulit hangat, batu dingin,
  air biru), bukan sekadar mengurangi kecerahan.

## 7. Perspektif lingkungan

- Proyeksi top-down miring "3/4": objek menghadap pemain (atap terlihat dari
  atas, dinding depan terlihat), seperti tile JRPG klasik.
- Petak tanah penuh memenuhi 32x32 tanpa margin; objek punya latar transparan
  supaya bisa ditumpuk di atas terrain.
- Transisi terrain memakai tepi tidak rata 3-5 px dengan garis rumput lebih
  gelap di batas.

## 8. Konvensi animasi

| Aset | Frame | FPS |
|---|---|---|
| Karakter idle | 2 | 4 |
| Karakter jalan | 4 | 8 |
| Air | 6 | 8 |
| Rumput bergoyang | 4 | 6 |
| Lentera berkedip | 4 | 8 |
| Kilau kristal | 4 | 6 |
| Daun jatuh | 4 | 8 |

- Siklus jalan: kontak kiri, lewat tengah, kontak kanan, lewat tengah; badan
  naik 1 px pada frame lewat.
- Idle: napas 1 px naik-turun, kedip pada frame kedua arah bawah.
- Loop harus mulus (frame terakhir menyambung ke frame pertama).

## 9. Lapisan

Setiap `.aseprite` berlapis bawah ke atas: `base`, `shade`, `highlight`,
`detail`, `outline`. Warna dipetakan ke lapisan berdasarkan kelasnya:

- `ink*` -> outline
- `*_h` -> highlight
- `*_s`, `*_d` -> shade
- aksen (mata, mulut, buckle, rune, petal) -> detail
- sisanya -> base

## 10. Yang harus dihindari

- Gradien halus, blur, atau piksel semi-transparan di dalam sprite.
- Mencampur aset unduhan bergaya lain ke dalam paket.
- Recolor saja untuk NPC baru - ubah siluet juga.
- Frame dengan ukuran atau jangkar berbeda.
