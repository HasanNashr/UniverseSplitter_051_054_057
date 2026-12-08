# HD2D_RENDERING_SPEC.md

Spesifikasi teknis untuk mendekati kualitas HD-2D tanpa mengubah arsitektur renderer utama tanpa persetujuan.

## Kondisi renderer saat ini

- Framebuffer perangkat lunak 240x160 RGBA (GBA-like) di Rust/WASM; setiap frame disalin ke `<canvas>` sebagai ImageData.
- Kamera 2D mengikuti pemain, dengan parallax dan grading lapisan di JavaScript (public/exploration.mjs).
- Palet per wilayah, partikel cuaca, bayangan blob, dan minimap sudah ada.
- Tidak ada depth buffer 3D, mesh, atau pipeline post-processing GPU.

## Opsi yang dievaluasi

| Opsi | Deskripsi | Risiko | Keputusan |
|---|---|---|---|
| A. 2.5D berlapis di renderer sekarang | Lapisan latar dengan parallax, sprite depth-sorted, blur berjenjang, bloom tiruan, grading | Rendah, menyentuh renderer kurang dalam | Prototipe pertama |
| B. Prototipe Three.js terisolasi | Sprite billboard di scene 3D ortografis, kamera miring, lampu, post-processing | Sedang, tetapi terpisah dari game | Prototipe kedua |
| C. Migrasi penuh ke Three.js/WebGL | Ganti renderer utama | Tinggi | **Butuh persetujuan terpisah** |

## Target pipeline prototipe

1. **Lapisan dunia**: langit, pegunungan jauh, bangunan, tanah, objek depan (alpha mask di sekitar pemain).
2. **Sprite**: piksel tajam, integer scale, shadow blob, depth sort berdasarkan sumbu Y.
3. **Kamera**: ortografis miring ringan (10-18 derajat), dead-zone follow, getaran pendek saat impact.
4. **Cahaya**: ambient per wilayah + lampu titik tiruan (lentera) dengan flicker.
5. **Post-processing** (urutan): bloom -> depth of field tilt-shift -> color grade -> vignette -> grain halus.
6. **Partikel/cuaca**: hujan, salju, daun, kunang-kunang; dibekukan saat reduced motion.

## Anggaran performa

- Resolusi internal tetap 240x160; post-processing pada 480x320 (2x) agar biaya kecil.
- Target 60 fps di desktop, minimal 30 fps di ponsel kelas menengah.
- VRAM < 150 MB; referensi perangkat pengguna: laptop RTX 4050 6 GB (mesin pengembangan ini RTX 2060 SUPER 8 GB).
- Tidak ada tekstur > 1024x1024; atlas UI digabung.

## Kriteria penerimaan

- [ ] Prototipe scene kampung/hutan berjalan di browser tanpa mengubah game utama.
- [ ] Sprite tetap tajam pada skala bilangan bulat.
- [ ] Perbedaan sebelum/sesudah terlihat pada tangkapan layar: kedalaman, cahaya, warna.
- [ ] Reduced motion mematikan DOF/glow beranimasi dan getaran kamera.
- [ ] Waktu frame terukur < 16 ms di desktop.
- [ ] Tidak ada regresi pada alur game yang ada bila prototipe diintegrasikan.
