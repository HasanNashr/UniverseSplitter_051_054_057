# ART_DIRECTION.md

Arahan seni orisinal Vector Valley untuk target HD-2D. Tidak menyalin aset atau desain karakter Octopath.

## Identitas

- Fantasi klasik hangat: malam berbintang, lentera emas, batu tua, hutan rimbun.
- Palet inti: gading #F1E7D2, emas #C5A46D, perunggu #8F7045, arang #141518, hijau lumut #719B79, merah HP #A94442, biru MP #497DA8.
- Suasana: tenang, intim, sedikit melankolis; bukan neon atau sci-fi.

## Aturan piksel

- Basis tile dan sprite karakter 16x16; layar internal 240x160; skala tampilan hanya bilangan bulat dengan NEAREST.
- Tanpa anti-aliasing; tepi tajam di grid piksel.
- Maksimal 3 tingkat nilai per material; highlight hanya untuk area kecil.
- Outline 1 piksel pada karakter; objek lingkungan boleh tanpa outline.
- Sumber cahaya konsisten dari kiri atas, termasuk bayangan yang dipanggang ke tekstur.[3]

## Proporsi dan siluet

- Siluet harus terbaca tanpa warna (lihat tes `four_silhouettes_are_distinct_even_without_color`).
- Karakter empat arah; minimal 2 frame langkah per arah; lari memakai siklus bob lebih cepat, bukan sprite berbeda.
- Untuk pertarungan, sprite boleh diperbesar bilangan bulat; jangan mengubah proporsi.

## Daftar aset yang dibutuhkan

| Kategori | Contoh | Sumber |
|---|---|---|
| Karakter | 4 anggota x 4 arah, frame langkah | assets/aseprite + gen_assets_rs.py |
| Portrait | 4 SVG | public/portraits |
| Musuh | slime, wisp, bat, pengawas, bos | assets.rs / battle_art.rs |
| Tile | rumput, pohon, es, angin, semak, jalan, air, bunga, reruntuhan, batu, dermaga, pasir | tiles.png |
| Properti | rumah, warung, lentera, pilar | digambar di lib.rs |
| UI | ornamen sudut, pembatas, kursor, perkamen | public/ui |
| Latar pertarungan | siluet per wilayah | battle_art.rs |

## Pipeline

1. Buat atau ubah di pipeline Python/Aseprite (`assets/aseprite/*.py`).
2. Ekspor PNG RGBA ke `assets/aseprite/`.
3. Jalankan `python assets/aseprite/gen_assets_rs.py`.
4. SDXL/ComfyUI hanya untuk tekstur atau konsep; hasil raster bukan aset final piksel kecuali diproses ulang ke grid 16x16.
5. Catat sumber dan lisensi setiap aset.

## Kriteria penerimaan

- [ ] Palet dan aturan piksel dipatuhi di semua aset baru.
- [ ] Aset diperiksa dengan `vision_analyze` bila memungkinkan.
- [ ] Metadata animasi (JSON) sesuai urutan frame.
- [ ] Semua tes proyek lulus setelah integrasi.
## Sources

[3] https://www.youtube.com/watch?v=K6wW0pO08LE — Unreal Fest Europe 2019: The Fusion of Nostalgia and Novelty in Octopath Traveler
