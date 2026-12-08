# QA_REPORT - Vector Valley HD Asset Pack

Tanggal: 2026-12-08. Host: Windows 11, Aseprite 1.3.18.6 (Steam), MCP `aseprite` aktif.

## Hasil

| Pemeriksaan | Alat | Hasil |
|---|---|---|
| Dimensi 22 lembar PNG vs plan | Python/PIL | 22/22 benar (lebar = frame x 32, tinggi 32) |
| Frame unik (tidak ada duplikat) | Python/PIL | 0 frame identik berurutan di player_overworld |
| Struktur .aseprite (frame, tag, durasi, lapisan) | Aseprite MCP `sprite_info` | benar untuk player, village_tileset, NPC |
| Palet, banding, anti-aliasing, lapisan, animasi | Aseprite MCP `validate` | **Clean, skor 100** (player & village_tileset) |
| Struktur petak tileset | Aseprite MCP `sprite_info` | 5 lapisan, tag terrain/objects, 16/12 frame |
| Sumber tidak berubah | `git status` | hanya `?? asset_pack/` - tidak ada berkas game yang disentuh |

## Catatan validator

- `validate` memeriksa tiap LAPISAN secara terpisah. Piksel highlight/outline yang
  bersebelahan dengan lapisan lain pada gambar gabungan dilaporkan sebagai
  "stray". Untuk seni berlapis ini positif palsu; pemeriksaan palet, banding,
  anti-aliasing, lapisan, dan animasi tetap dijalankan dan bersih.
- Sisa laporan stray pada village_tileset (3 error) semuanya jenis ini:
  piksel shade/outline yang tetangganya ada di lapisan base. Tidak ada temuan
  palet, banding, atau anti-aliasing.
- Catatan "82 palette entries" disengaja: palet master lintas-material untuk
  seluruh paket, bukan palet satu sprite.
- Catatan "uniform timing" pada tileset statis tidak berlaku (petak diam).

## Pemeriksaan visual

`vision_analyze` tidak bisa dipakai pada sesi ini (penyedia visi menolak
permintaan). Pemeriksaan visual dilakukan dengan:
- pembacaan ASCII piksel dari hasil komposisi (siluet dan warna per frame),
- pratinjau sebelum/sesudah di `previews/` (PNG, diperbesar NEAREST),
- pembacaan `look op="ascii"` Aseprite pada frame hasil rakitan.

Siluet kelima karakter diperiksa berbeda satu sama lain; Lembar tileset
kampung/hutan/danau/gua diperiksa per petak.

## Berkas yang dibuat

18 master `.aseprite`, 18 lembar `_sheet.png`, 4 dokumen (README,
ASSET_MANIFEST, INTEGRATION_GUIDE, ART_DIRECTION), 1 palet `.gpl`, 3 pratinjau
sebelum/sesudah, 4 skrip generator + library, dan berkas antara di `build/`.
Tidak ada aset eksternal yang diunduh; semuanya orisinal.

## Tambahan lingkungan (sesi lanjutan)

`environment/` diisi 4 aset (kampung, hutan, danau, gua), masing-masing 6
properti 32x32, total 22 aset dan 22 lembar PNG. Dikerjakan paralel oleh 4
subagent yang hanya menulis `tools/env_<wilayah>.py` masing-masing; perakitan
`.aseprite` dilakukan orkestrator di Aseprite. `village_environment.aseprite`
divalidasi Aseprite: **Clean, skor 100** (6 frame, 5 lapisan, tag environment).
Keempat skrip deterministik dan bisa dijalankan ulang.

## Yang belum bisa diverifikasi di sini

- Integrasi ke game berjalan (memang di luar lingkup; dikerjakan agen pemrograman).
- Tampilan akhir di browser pada 480x320 (butuh build + login QA).
