# Vector Valley Asset Pack Vol. 1 - audit

Sumber: `assets/source/vector_valley_pack/` (paket asli dipertahankan utuh).
Laporan mesin: `docs/assets/vector_valley_pack_validation.json`.
Pemeriksaan gambar memakai vision analysis pada salinan nearest-neighbor;
hasilnya dicatat apa adanya di bawah.

## Ringkasan

Paket ini adalah **kumpulan kandidat produksi**, bukan library siap pakai.
README-nya sendiri menyatakan tidak pernah diuji di engine. Yang layak
diintegrasikan lebih dulu: atlas karakter 4 arah, sebagian prop kampung, dan
atlas terrain sebagai sumber tile. Yang belum layak dipakai langsung: ikon,
background, concept board, dan animasi selain walk.

## Karakter (`characters/`)

| Item | Temuan |
| --- | --- |
| Format | 4 atlas 384x384 RGBA, cell 96x96 (4 kolom x 4 baris), plus 64 frame terpisah. |
| Baris | `down`, `left`, `right`, `up`; kolom 0 pose berdiri, kolom 1-3 pose jalan. |
| Anchor | Baseline kaki konsisten di y=88 pada semua frame (divalidasi per frame). |
| Ukuran tubuh | Vektor 71 px, Lina 71 px, Bram 78 px, Sari 69 px di dalam cell 96. |
| Animasi | Frame berbeda nyata (2.000-3.400 px berbeda antar kolom), tetapi **belum ada idle, combat, cast, guard, hit, victory, defeat, portrait, atau menu art**. |
| Sisi kiri/kanan | Baris kiri dan kanan tampak seperti mirror; detail asimetris (scarf, bunga rambut) bisa bertukar sisi. Perlu dicek saat memakai pose samping. |

Kesimpulan: siap dipakai sebagai **field idle/walk 4 arah**. Animasi tempur dan
potret masih harus dibuat terpisah.

## Prop (`props/`)

14 objek RGBA dengan dua resolusi. Penilaian vision pada contact sheet:

- Siap: `house_red`, `house_thatch`, `tree_pink`, `tree_green`, `well`,
  `market_stall`, `chest_red`, `crate`, `barrel`.
- Perlu perbaikan sebelum dipakai besar: `signpost` dan `flower_bush` terlalu
  sederhana dibanding set lain; `lamp_post` terlalu tipis pada skala game.
- Masalah: `fence` dan `bridge_wood` digambar sebagai elevasi datar sementara
  rumah/well/stall memakai pandangan 3/4; pixel density keduanya lebih kasar.
- Tidak ada bayangan tanah di artwork; kontak bayangan ditambahkan di scene.

Tree hijau dan pink berbagi trunk yang sama (palette swap).

## Terrain (`tilesets/`)

Atlas 10x10 tile 32x32. Vision dan analisis piksel menyimpulkan:

- Gaya konsisten (satu palet, satu tangan), tetapi strukturnya **sampler**:
  transisi hanya tersedia untuk rumput<->tanah dan pasir<->air; tidak ada
  rumput<->pasir atau tanah<->air; sudut banyak yang hilang.
- Setiap tile membawa garis grid gelap 1 px dari source sheet. Ini penyebab
  grid terlihat saat di-tile. Sudah diperbaiki di pipeline:
  `village_32px_atlas_clean.png` (crop 1 px + mirror pad, tervalidasi piksel).
- Sparkle air dan fringe rumput berulang identik; tidak ada frame animasi air.
- Tidak ada pohon, atap, atau interior di atlas ini.
- Tanpa collision/terrain mask bawaan; dikonfigurasi manual di TileSet.

## Ikon (`icons/board_crops/`)

33 crop 48x48 **RGB dengan latar gelap ikut terbakar** - bukan simbol
transparan. Dua bahasa visual bercampur: ikon objek painterly dan glyph neon.
Dipakai hanya sebagai draft/ikon tema gelap; perlu diekstrak ulang dengan alpha
sebelum masuk produksi.

## Background (`backgrounds/preview/`)

4 crop kecil RGB (375x169) tanpa layering. Ini plate datar untuk prototipe
komposisi, bukan parallax layer. Perlu digambar ulang pada resolusi penuh dan
dipisah per layer.

## Concept board (`concept_boards/`)

6 lembar 1536x1024 berisi label dan latar yang sudah menyatu, desain karakter
yang **berbeda dari atlas kanonik** (contoh: Vektor rambut navy, Lina twin-tail
pink, Bram berkacamata, Sari rambut ungu panjang), serta skala yang tidak
konsisten (karakter hampir setinggi pintu). Vision menilai kualitas ide
arsitektur/paletanya bagus, tetapi aset ini **reference-only** dan tidak boleh
diimpor sebagai art jadi.

## QA (`qa/`)

Contact sheet, bukan screenshot engine. Tidak membuktikan tiling, collision,
atau animasi.

## Yang belum ada di paket

Portrait, ekspresi wajah, menu illustration, animasi idle/combat/skill/guard/
hit/victory/defeat, enemy/boss sprite, VFX transparan, atlas hutan/dungeon,
interior, UI final, audio.
