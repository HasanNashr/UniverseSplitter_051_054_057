# M10.9 · Integrasi combat final

Pekerjaan ini melanjutkan M10.1–M10.8 yang sudah diterima secara sementara.
M10.9 tidak menambah mekanik, aset, atau mengubah tuning M10.8.

## Matriks verifikasi closeout

| Item | Hasil | Bukti |
|---|---|---|
| Compact 844x390 + teks 150%: command/timing tidak terpotong di atas | **PASS** | `BattleV2Smoke -- --compact-landscape --large-text --reduced-motion`: 0 failures; `build/m10.9/layout-fix/final-compact150/command.png`, `timing-input.png` |
| Skill panel tidak menimpa namaplate musuh; nama, HP, weakness, Break tetap terbaca | **PASS** | `final-compact150/skill-preview.png`; 0 failures; panel skill berakhir di x=307, panel musuh mulai x=323 |
| Akses numeric damage preview dan empat diagram vektor di compact | **PASS** | `final-compact150/numeric-preview.png`; `vector-modes-kind0/{resultan,skalar,dot,proyeksi}-0.png`; smoke memastikan keempat diagram dan kedua baris numerik dapat di-scroll penuh ke viewport |
| Skala 100% dan layout desktop standar tetap | **PASS** | Smoke compact100, 1280x720, 1366x768, 1920x1080: 0 failures; 75 asersi paritas rect Rust/GDScript |
| Web Rust produksi: eksplorasi, battle, kemenangan, reward, save/load UI, reload browser | **PASS** | Satu battle normal Pengawas menang: Koin +5 / JP +2; save UI Slot 1; posisi berubah, reload, Continue Slot 1 memulihkan posisi dan progres |
| Web GDScript fallback produksi: eksplorasi, battle, reward, return, save/load UI, reload browser | **PASS** | Pengawas 50 HP dikalahkan; “Menang! +5 koin” dan HUD 10→15 koin; posisi tersimpan dipulihkan setelah reload. Re-save tambahan setelah kemenangan tidak diuji |
| Battle lengkap pada Windows Rust release | **PASS** | `build/m10.9/closeout/windows-final/`: export final yang dibangun ulang; Pengawas 50→0 dengan 4 input Serang; Koin +5 / JP +2; kembali ke Hutan Titik; save berisi 15 koin, trainer cleared, +2 JP tiap regu |
| `Phase15Runner` dan selisih combat 312 vs 310 | **PASS** | Timing close 0,12 s diperbaiki tanpa mengubah asersi: 26 checks / 0 failures dua kali + reduced motion. `--require-backend=rust` menambah tepat 2 asersi backend: 310 → 312 |
| Audio normal di desktop dan Web | **PASS** | PCK release Windows: 69.120 frame, peak 0,023816 (WASAPI). Web Rust: peak 0,396127; fallback: 0,461611; context running |
| Handling tanpa audio driver tidak menonaktifkan audio desktop/Web normal | **PASS** | Gate `DisplayServer.get_name() != "headless"`; normal Windows/Web tetap aktif dan menghasilkan sinyal nonzero |
| Performance budget lama | **DEFERRED M11** | PerfRunner 159 lulus / 4 gagal; budget tidak diubah |

## Perubahan implementasi

### Compact 844x390 pada teks 150%

`scripts/battle/v2/battle_interface_v2.gd` dan
`rust/src/scripts/battle/v2/battle_interface_v2.rs`:

- Mode komposisi memakai viewport perangkat sebenarnya, bukan ukuran logis yang
  menyusut karena skala teks.
- Pada `tight` (slim landscape dengan tinggi logis < `tight_height` 340), command
  deck memakai dua kolom sehingga header, Boost, Serang, Skill dan Tangkis
  tidak terpotong di atas.
- Lane tengah khusus untuk intel musuh memisahkan nama, HP numerik, weakness dan
  badge Break dari skill panel dan status regu. Badge Break ditata ulang ke lane
  yang sama; pada layout standar dikembalikan ke `IntelRow`.
- Turn order ditempatkan di footer, tinggi diagram diplot disesuaikan ke 50 px
  pada mode tight, dan baris detail dibatasi dua baris dengan ellipsis.
  Teks tidak diperkecil dan skala 150% tetap berlaku.
- Rumus gameplay, damage, AP dan balance tidak berubah. Layout Rust dan fallback
  GDScript memakai input serta hasil rect yang sama.

Akar masalah sebelumnya: skala teks membuat ukuran logis 562x260 sehingga
layar 844x390 jatuh ke komposisi compact; arena hanya mendapat 54 px dari
minimum 96 px. Perbandingan visual: `build/m10.9/layout-fix/before/` versus
`build/m10.9/layout-fix/final-compact150/`.

### Tes

- `tests/ui/run_battle_v2_smoke.gd`: asersi baru untuk command deck di dalam
  viewport, skill panel tidak menutupi intel musuh, nama/weakness tanpa baris
  tersembunyi, turn order tidak menutupi nama, timing panel di dalam viewport,
  dan diagram compact di dalam viewport scroll.
- `tests/benchmark/run_battle_v2_capture.gd`: menolak capture `--vector-modes`
  yang tidak benar-benar menampilkan preview vektor.
- `tests/ui/run_phase15.gd`: menunggu penutupan puzzle yang dimiliki world,
  dibatasi 1 detik; asersi asli tidak diubah.

## Production gameplay dan save/load

Bukti utama ada di `build/m10.9/closeout/`.

- **Windows Rust release final** (`build/m10.9/exports/windows-rust-release/VectorValley.exe`,
  dibangun ulang 2026-12-23):
  - Startup `[VV-RUST] backend=rust entry=VvMain.preview_mode probe=pong`.
  - Input keyboard OS foreground dengan hwnd/PID terverifikasi; tanpa injeksi
    script, teleport atau penulisan state.
  - Empat input **Serang** (Space) menurunkan HP Pengawas 50 → 35 → 23 → 9 → 0.
  - Hasil: **Kemenangan**, **Pengawas dikalahkan.**, **Koin +5**, **JP +2**.
  - Lanjut kembali ke Hutan Titik; quick save menunjukkan map 1, posisi
    `(112, 25.8)`, 15 koin, trainer pertama cleared, JP
    `[[2,0,0,0],[0,2,0,0],[0,0,2,0],[0,0,0,2]]`, dan battle outcome `won`.
  - Screenshot: `windows-final/victory.png`, `windows-final/return-field.png`;
    data: `windows-final/result.json`.

- **Web Rust production** (`build/m10.9/exports/web-rust/index.html`):
  - Browser Chromium via CDP, input mouse dan keyboard fisik; console
    `backend=rust ... probe=pong`.
  - Battle normal Pengawas 50 HP menang; reward **Koin +5 / JP +2**; kembali ke
    eksplorasi.
  - Save melalui menu **Simpan** ke Slot 1 (revisi 1). Posisi tersimpan di
    Kampung Vektor `(7,6)` (tile), 10 koin.
  - Pemain bergerak ke tile `(13,6)`, browser di-reload, **Lanjutkan perjalanan → Slot 1**.
    Posisi pulih ke `(7,6)`.
  - Setelah battle, save UI Slot 1 di Hutan Titik berisi 15 koin, posisi
    `(112, 38.4)`, trainer pertama clear, dan +2 JP tiap anggota. Setelah reload
    dan load, posisi pulih `(7,2)`. Save ulang ke Slot 2 menunjukkan data
    `world`, `party` dan `journal` identik dengan Slot 1.
  - Export final yang dibangun ulang diuji boot dan restore: `final-rust-title.png`,
    `final-rust-restored.png`; console `backend=rust ... probe=pong`.
  - Screenshot/data: `production/rust-victory.png`,
    `production/rust-postbattle-save.png`,
    `production/rust-restored-final.png`,
    `production/rust-persisted-slot.json`,
    `production/rust-restored-state-comparison.json`.
  - Catatan harness: sesi browser sempat reset ke `about:blank` saat idle;
    tidak menyerupai kegagalan input atau storage game. Pengujian dilanjutkan
    dengan controller Edge CDP mandiri dan input normal yang sama.

- **Web GDScript fallback production**
  (`build/m10.9/exports/web-gdscript-fallback/index.html`):
  - Console: `no GDExtension support`, `[VV-RUST] backend=gdscript entry=Main._gd_preview_mode`.
  - Pengawas 50/50 dikalahkan dengan delapan siklus tekan/lepas Space; tampil
    **“Menang! +5 koin”**; menu menunjukkan 15 koin dari 10; kembali ke Hutan
    Titik `(7,2)`.
  - Save UI Slot 1 di Kampung Vektor `(7,6)` (IndexedDB `/userfs`, file
    `slot1.json` revision 1), pemain bergerak ke tile `(9,6)`, browser reload,
    Continue Slot 1 memulihkan `(7,6)`.
  - Export fallback final dibangun ulang dan diuji boot: console
    `[VV-RUST] backend=gdscript entry=Main._gd_preview_mode`.
  - Bukti: `fallback/report.json` dan screenshot 01–12. Re-save tambahan
    setelah kemenangan di fallback tidak selesai saat sesi harness reset, jadi
    tidak dilaporkan sebagai bukti persistensi reward fallback.

## Phase15 dan jumlah check combat

- Baseline `res://tests/ui/Phase15Runner.tscn`:
  `FAIL: close resumes world`,
  `PHASE 15 PUZZLES AND ART: 26 checks, 1 failures`, exit 1.
- Penyebab: tes memeriksa langsung setelah `_close()` padahal close beranimasi
  0,12 s; dengan reduced motion close sinkron, jadi `await closed` saja juga
  tidak cukup.
- Perbaikan hanya di `tests/ui/run_phase15.gd`: polling
  `world.puzzle_layer == null` dengan deadline 1 detik. Semua asersi asli tetap.
- Hasil:
  - `PHASE 15 PUZZLES AND ART: 26 checks, 0 failures` (dua run terpisah, exit 0).
  - Fixture reduced-motion: 26 checks, 0 failures, exit 0.
- Selisih combat 312 vs 310: `tests/combat/run_tests.gd` baris 76 dan 529
  menambah masing-masing satu asersi backend hanya saat
  `--require-backend=rust`. Pada kode yang sama:
  - default: `== 310 checks, 0 failures ==`
  - `--require-backend=rust`: `== 312 checks, 0 failures ==`
  - `--m107 --require-backend=rust`: `== M10.7 targeted combat 185 checks, 0 failures ==`
- Log: `build/m10.9/closeout/phase15/`.

## Audio

Tidak ada perubahan perilaku audio yang diperlukan untuk runtime desktop/Web
normal.

- Gate di `scripts/cinematics/audio_director.gd:453` hanya memeriksa
  `DisplayServer.get_name() != "headless"`. Ini bukan deteksi driver/output
  audio fisik.
- Headless + Dummy: `_can_play=false`, stream terpasang, playback stopped,
  PCM peak 0.
- Windowed + Dummy: `_can_play=true`, playback berjalan, peak 0,0238177.
  Ini menunjukkan Dummy dapat melakukan mixing pada runtime Godot 4.8;
  komentar lama “never mixes” tidak akurat.
- Headless + WASAPI: `_can_play=false`, playback stopped, peak 0 meskipun
  driver nyata dipilih.
- Normal Windows dan Web bukan headless sehingga playback tetap aktif.
  Pengukuran PCM:
  - PCK Windows debug (dipasang pada runtime Godot 4.8): 64.512 frame,
    posisi 1,358 s, peak 0,0238164.
  - PCK Windows release: 69.120 frame, posisi 1,440 s, peak 0,0238164.
  - Web Rust: konteks `running`, peak 0,396127.
  - Web GDScript fallback: konteks `running`, peak 0,461611.
- Batas: capture PCK bukan capture audio dari proses EXE standalone; tidak ada
  sertifikasi mendengar manusia atau speaker fisik. Log: `build/m10.9/closeout/audio/`.

## Regresi yang sudah diverifikasi sebelumnya

Bagian ini dipertahankan dari run regresi penuh M10.9; perubahan closeout
hanya pada layout test, layout Rust/GDScript, dan tes Phase15, lalu diverifikasi
dengan runner terarah di atas.

| Suite | Hasil |
|---|---|
| Math | 274 lulus, 0 gagal |
| Combat | 310 checks, 0 failures (312 dengan `--require-backend=rust`) |
| UI | 271 checks, 0 failures |
| Modern battle / save / story | 39 / 14 / 9 checks, 0 failures |
| Save continuity | 174 checks, 0 failures |
| RPG core / UI | 254 / 67 checks, 0 failures |
| Parity | 23 lulus, 0 gagal |
| Legacy content | 519 lulus, 0 gagal |
| Pack assets | 475 lulus, 0 gagal |
| World | 567 lulus, 0 gagal |
| Region layout | 671 lulus, 0 gagal |
| Region terrain | 335922 lulus, 0 gagal |
| Cinematics data / scene | 139 / 77 checks, 0 failures |
| Exploration V2 smoke 1280x720 | 0 kegagalan |
| Exploration V2 smoke 844x390 + teks 150% | 0 kegagalan |
| Playthrough main | PASS - mencapai ending, tanpa teleport atau tulis state |
| Playthrough full | PASS - 6 battle, 6 menang, ending (plan=full) |
| PerfRunner | 159 lulus, 4 gagal (budget performa lama, lingkup M11) |

## Ekspor final dan bukti visual tambahan

Empat preset diekspor dari working tree ini dengan Godot 4.8. Modul Rust final
dibangun ulang dari sumber yang sama (`cargo --locked --release`; Web memakai
toolchain nightly-2026-12-16, Emscripten 6.0.12, dan cache yang sudah ada).
DLL release dan `vector_valley_rust.wasm` di folder ekspor identik SHA-256
dengan hasil build.

- Windows Rust debug: `build/m10.9/exports/windows-rust-debug/VectorValley.exe`
- Windows Rust release: `build/m10.9/exports/windows-rust-release/VectorValley.exe`
- Web Rust: `build/m10.9/exports/web-rust/index.html`
- Web GDScript fallback:
  `build/m10.9/exports/web-gdscript-fallback/index.html`

Bukti visual tambahan yang dipertahankan:

- Empat mode diagram compact:
  `build/m10.9/layout-fix/vector-modes-kind0/{resultan,skalar,dot,proyeksi}-0.png`.
- Feedback pendidikan:
  `build/m10.6/roh-summary.png` menampilkan prakiraan damage, diagram vektor,
  resultan, dot product, dan bonus arah.
- Fase Arus Penjaga:
  `build/m10.7/P1.png` (Fase 1 · Bangkit di 50% HP (+36)) dan
  `build/m10.7/P2.png` (Fase 2 · Pusaran; panduan “Racun atau Break meredam”),
  serta `build/m10.7/projection.png`.

## Batas

- PerfRunner masih 4 kegagalan budget lama; didefer ke M11.
- Audio diverifikasi lewat capture PCM, bukan pendengaran manusia.
- Bukti Web fallback untuk battle dan save/reload berasal dari satu export
  produksi; export fallback final hanya diuji boot setelah rebuild layout.
  Re-save fallback setelah kemenangan tidak terverifikasi.
- Tidak ada commit atau push dalam pekerjaan M10.9 ini.
