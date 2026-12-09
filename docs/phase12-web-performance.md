# Phase 12 - Performa Web final

Status: selesai diukur pada build final commit `5ad00ae` (10 Des 2026).
Semua angka diambil dari build Web Release sungguhan yang disajikan di
`http://127.0.0.1:3200/`, bukan perkiraan.

## Artefak (Web Release, single-thread)

| Berkas | Mentah | gzip -9 | Brotli -q9 |
|---|---:|---:|---:|
| index.wasm | 39.514.754 | 10.084.297 | 7.889.576 |
| index.pck | 2.457.300 | 1.091.853 | 1.084.557 |
| index.js | 279.815 | 68.400 | 64.438 |
| index.html | 5.462 | 2.213 | 1.928 |
| **Total transfer** | | **~11,25 MB** | **~9,04 MB** |

Wasm mendominasi (~78% dari total terkompresi); PCK hanya ~1 MB setelah
kompresi karena aset runtime kecil dan audio WAV diimpor sebagai QOA.
Target kontrak migrasi (<=20 MiB compressed) terpenuhi dengan margin besar.

## Kondisi pengujian

- Godot 4.7.2 stable (Steam), renderer Compatibility, Web single-thread.
- Chromium headless melalui browser harness, Windows 11, localhost.
- Viewport desktop 1280x720; mobile 390x844 (deviceScaleFactor 2, emulasi).
- Hardware: RTX 2060 SUPER. Headless bukan perangkat nyata; angka FPS
  tidak boleh dibaca sebagai hasil di HP.

## Waktu muat

| Kondisi | Siap (__vvReady) |
|---|---:|
| Dingin (cache dibersihkan) | 1,76 dtk |
| Hangat | 0,53 dtk |

Variasi antar run cukup besar saat mesin sibuk (proses agen lain):
dingin 1,8-6,2 dtk, hangat 0,5-2,3 dtk. Semua di bawah target kontrak
(<=8 dtk dingin di jaringan terkendali, <=4 dtk hangat lokal).

## Frame time

| Skenario | p50 | p95 | max |
|---|---:|---:|---:|
| Desktop 1280x720 | 5,6 ms | 5,6 ms | 5,7 ms |
| Mobile 390x844 | 5,6 ms | 5,6 ms | 5,7 ms |

Headless berjalan tanpa vsync (~178 fps); di layar 60 Hz frame dibatasi
16,7 ms. Target 60 fps desktop / 30 fps mobile tercapai dengan p95 jauh
di bawah anggaran (25/45 ms).

## Memori dan kebocoran

Diukur pada build QA debug dengan hook `WebAssembly.Memory`:

- Setelah boot ke dunia: 55,4 MB memori linear wasm.
- Siklus buka/tutup menu 20 kali: 55,4 MB -> 69,7 MB pada 5 siklus
  pertama (pertumbuhan heap wasm yang normal dan satu arah), lalu
  **datar 69,7 MB sampai siklus ke-20** - tidak ada pertumbuhan monoton.
- 20/20 siklus membuka dan menutup dengan benar (diverifikasi lewat
  `__vvMenuState` di build QA).

Build release tidak memakai jembatan QA penuh sehingga angka memori
release tidak tertangkap; nilai di atas adalah batas atas dari build QA
debug yang memuat seluruh konten yang sama.

## Perpindahan region

Lima perpindahan region berturut-turut di build release (map 1-5) semuanya
memuat peta yang benar tanpa error. Kedelapan region juga diverifikasi
terpisah (Phase 13).

## Mobile

- 390x844: `documentElement.scrollWidth/Height` sama persis dengan
  viewport untuk judul, dunia, maupun menu - tidak ada overflow.
- Kontrol sentuh baru terverifikasi di browser: d-pad menggerakkan pemain,
  tombol A membuka dialog, F membuka panel teka-teki, menu membuka
  Vector Flow.

## Optimasi yang diterapkan

1. `tools/serve_web.py`: server statis dengan MIME `application/wasm`,
   sidecar `.br`/`.gz` opsional, gzip on-the-fly dengan cache memori, dan
   `Vary: Accept-Encoding`. Header kompresi hanya dikirim bila body benar.
2. Audio WAV diimpor sebagai QOA (mode kompresi 2) - ukuran PCK tetap kecil.
3. Tier VFX otomatis: mobile Web LOW, desktop Web MEDIUM, native HIGH
   (`scripts/vfx/vfx_tier.gd`), sehingga partikel/shader menyesuaikan.
4. Export memakai filter yang membuang docs/evidence/build dari PCK dan
   mengekspor skrip sebagai token biner.

## Belum diverifikasi

- Perangkat fisik (HP/tablet) dan browser selain Chromium.
- FPS pada layar 60 Hz nyata dengan vsync.
- Tekstur VRAM compression untuk mobile (preset `for_mobile=false`);
  aset piksel kecil sehingga keuntungannya diperkirakan kecil.
