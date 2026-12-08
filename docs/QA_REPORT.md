# QA_REPORT.md

Hasil verifikasi terakhir (2026-12-08, branch `hd2d`).

## Otomatis

| Pemeriksaan | Perintah | Hasil |
|---|---|---|
| Tes Rust | `cd game_wasm && cargo test` | 132 lulus, 0 gagal |
| Tes JavaScript | `node --test "tests/"*.test.mjs` | 82 lulus, 0 gagal |
| Validator peta | `python tools/validate_maps.py` | 8/8 peta lulus |

## Browser (Chromium via CDP, localhost:3000)

WASM dibangun ulang dengan `wasm-pack build --target web --out-dir ../public/pkg`
lalu diuji langsung lewat engine di halaman:

| Uji | Hasil |
|---|---|
| Buffer framebuffer | 614.400 bita = 480x320x4 |
| Kedelapan peta dirender | 153.600/153.600 piksel opak per peta |
| Ukuran peta | Kampung 64x48; Hutan 160x160; enam peta lain 96x96 |
| Memori WASM saat Hutan 160x160 | ~150 MB |
| Kamera bergeser (peta besar) | 139.537 piksel berbeda antara dua posisi |
| Pertarungan dipicu lewat posisi musuh | Layar battle terisi penuh, teks "Musuh menghadang!" |
| Renderer lapangan JS penuh + post-processing | Berjalan pada frame asli 480x320 |
| Dialog NPC wilayah perluasan | Penebang Rimba, Penjual Rempah, Syabandar merespons |
| Papan wilayah perluasan | Papan hutan "Patok rimba..." terbaca |

## Tidak diuji sesi ini

- Login, simpan, dan muat lewat form halaman (memerlukan akun uji; vault
  browser tidak berisi akun localhost dan kata sandi tidak boleh diketik
  lewat tool).
- Perangkat ponsel fisik, pembaca layar, dan FPS di perangkat lemah.
- Inspeksi visual penuh (tool vision menolak gambar di lingkungan ini);
  kualitas visual hanya diperiksa lewat sampling piksel dan struktur buffer.

## Catatan regresi

- Semua tes lama tetap hijau setelah resolusi 480x320 dan perluasan peta.
- Aset 32px diuji lewat jalur `SCALE=1` di Rust; jalur 2x diverifikasi di
  browser, bukan oleh `cargo test`.
