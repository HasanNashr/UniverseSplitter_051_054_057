# KNOWN_ISSUES.md

Masalah dan batasan yang diketahui. Perbarui saat keadaan berubah.

## Aset dan seni

- Detail 32px masih hasil perbesar 2x desain 16px + penyempurnaan subpiksel,
  belum gambar ulang tangan penuh (master prompt bab 5, 16-18).
- `.aseprite` 32px masih satu layer datar tanpa frame/tag per pose.
- Sprite player, NPC, dan musuh belum didesain ulang; masih bentuk lama.
- Latar pertarungan prosedural, belum aset arena berlapis.

## Renderer dan skala

- `world_buf` mengalokasikan seluruh peta 2x. Hutan 160x160 memakai ~104 MB
  (memori WASM ~150 MB). Target 256x256/512x512 butuh rendering per chunk.
- Tidak ada fog of war penuh atau peta dunia interaktif terpisah; jurnal
  wilayah dan minimap HTML sudah ada.
- Renderer HD-2D 3D (`public/hd2d-three.html`) masih prototipe terisolasi,
  belum diintegrasikan.

## Konten

- Peti baru terkendala bit flag yang hampir habis; gunakan kunci tambahan di
  `stage_state` untuk hadiah baru.
- Interior gedung belum bisa dimasuki.
- NPC belum punya jadwal harian; perilaku masih diam/statis.
- Wilayah perluasan baru berisi NPC, papan, musuh, dan pengawas; belum ada
  misi atau puzzle baru di sana.

## QA

- Playwright belum terpasang; QA browser memakai Chromium/CDP manual.
- Inspeksi visual penuh bergantung pada tool vision. Bila vision tidak
  tersedia, QA hanya bisa memakai sampling piksel dan statistik buffer.
- Login dan simpan-muat otomatis memerlukan akun uji di vault; jangan
  mengetik kata sandi lewat tool browser.
- Validasi di ponsel fisik dan akun pengguna asli belum dilakukan.
- FPS belum diukur secara resmi di perangkat lemah.

## Operasional

- Server QA dari sesi lama bisa tetap berjalan di port 3000. Matikan dulu
  sebelum `cargo run`, kalau tidak build lama yang tersaji.
