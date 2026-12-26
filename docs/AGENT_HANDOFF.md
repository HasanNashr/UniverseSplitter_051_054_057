# Vector Valley development handoff

## M10-A.1 · Arah dan audit audio

- [M10_AUDIO_DESIGN.md](M10_AUDIO_DESIGN.md) memuat inventaris 18 WAV dan
  pengukuran PCM, audit AudioService/AudioDirector, arah orisinal untuk delapan
  region, prioritas P0/P1/P2, spesifikasi produksi dan gate M10-A.2–A.5.
  Gunakan ulang delapan ambience, audio cinematic, one-shot dan profil langkah;
  pertahankan loop lama sebagai fallback. Tidak ada path WAV hilang atau sampel
  full-scale. Kualitas dengar dan playback baru belum diuji.
- `AGENTS.md` kini mengabadikan Development Efficiency Policy dari M10.9:
  batasi bacaan, batch pekerjaan, pakai ulang bukti/harness/cache, jaga pin
  toolchain, dan ukur waktu per fase. Catatan waktunya ada di dokumen desain.
- Langkah berikutnya (belum dikerjakan): M10-A.2, pilot dua loop Rumah/battle
  umum dan spike satu OGG terhadap WAV; periksa seam, Web unlock, crossfade
  cepat, dan A/B sebelum menambah cakupan. Selidiki dari reproduksi terfokus;
  jangan anggap risiko statis sebagai kegagalan runtime yang sudah terbukti.
- Tidak ada produksi aset, perubahan gameplay, build/ekspor, regresi penuh,
  commit, atau push pada fase ini. Perubahan lokal sebelumnya dipertahankan.

## Sprint 05 · Bagian Hasan (2026-12-20)

- Cakupan: L1 Altar Ortonormal dan L3 Guardian Eigen dengan lima fungsi baru:
  `is_subspace_under_samples`, `gram_schmidt_3d`, `eigenvalues_2x2`,
  `eigenspace_basis_2x2`, `verify_eigenvector` di
  `core/math_model/matrix_lab.gd` dan
  `rust/src/core/math_model/matrix_lab.rs` (+ `algorithms.rs`).
- Integrasi: marker `altar` (216,120) dan `guardian` (472,120) di
  `scenes/world/regions/MenaraPrisma.tscn`; form L1/L3 dan stage visual
  (kristal miring -> tiga sumbu, Guardian 3 pip + pukulan) di
  `scenes/ui/advanced/AdvancedPuzzleRoom.tscn`; flag `subspace_verified`,
  `ortho_gate_unlocked`, `tower_boss_defeated` di
  `scripts/world/world_state.gd` (snapshot, quick save, slot RPG, save lama
  default false).
- Alur: L1 -> L2 -> L3 (`advanced_puzzle_prerequisite`). L1 mengisi kedua flag
  altar; L3 mengisi flag boss. Jawaban L1 menilai basis dari sifat ortonormal
  (tanda bebas), L3 menolak vektor eigen nol dan memakai residual relatif.
- Guardian: tiga titik perisai, tombol serangan biasa memantul tanpa
  mengurangi HP, jawaban valid memicu tiga pukulan 0,4 detik (instan pada
  reduced motion). Boss dijalankan di panel L3 mengikuti starter5; BattleState
  lapangan tidak diubah.
- Validasi: Cargo matrix_lab 28/0; Godot MatrixLab 142/0 (Rust dan fallback);
  AdvancedPuzzleSmoke 355/0 headless dengan Rust; regresi World 567/0,
  Region Layout 671/0, Save Continuity 174/0, UI 271/0, Math 274/0.
- Cheat teleport pengembangan: di dunia ketik `hasan123hasan123` untuk
  membuka form, lalu isi `map,x,y` (atau `x,y`) dan tekan Teleport/Enter;
  Esc membatalkan. Dapat dimatikan dengan ProjectSetting
  `vector_flow/cheats = false`. Smoke menguji jalur ini.
- Filter `--only=<ruangan|basement|tower>` pada AdvancedPuzzleSmoke
  memungkinkan pengujian satu ruangan atau satu grup.
- Bukti: log pengujian di sesi ini; tangkapan layar belum dibuat karena semua
  uji berjalan headless. Rincian di [SPRINT45_HASAN.md](SPRINT45_HASAN.md).
- Sisa: verifikasi visual/browser (Web Rust dan fallback), pointer/touch,
  build WebAssembly landscape, serta regresi penuh dan playthrough oleh
  Hermes.

## Sprint 04/05 · Bagian Iqbal (2026-12-20)

- Cakupan: B2 Kalibrasi SPL, B3 Lift Matriks, dan B4 Verifikasi Rank dengan
  lima fungsi baru: `solve_spl_non_homogen`, `solve_spl_homogen`,
  `cross_product_3d`, `transpose`, `rank_and_nullity` di
  `core/math_model/matrix_lab.gd` dan
  `rust/src/core/math_model/matrix_lab.rs` (+ `algorithms.rs`).
- Integrasi: marker `spl` (344,24), `lift` (472,24), `rank` (600,24) di
  `scenes/world/regions/MenaraPrisma.tscn`; form B2/B3/B4 dan stage visual
  di `scenes/ui/advanced/AdvancedPuzzleRoom.tscn`; flag
  `spl_calibrated`, `lift_activated`, `skill_rank_verified` di
  `scripts/world/world_state.gd` (snapshot, quick save, slot RPG, save lama
  default false).
- Alur: B2 memerlukan B1, B3 memerlukan B2, B4 memerlukan B3
  (`advanced_puzzle_prerequisite`). Ruangan terkunci menolak dibuka dengan
  toast. Setelah B4, `basement_puzzles_complete()` menampilkan toast
  basement 4/4 dan label tangga keluar terbuka.
- Validasi: Cargo matrix_lab 11/0; Godot MatrixLab 60/0 (Rust dan
  fallback); AdvancedPuzzleSmoke 246/0 headless dan 266/0 dengan capture di
  1280x720, 960x540 teks 150%, 1366x768, dan 1920x1080; regresi Math 274/0,
  World 567/0, Region Layout 671/0, Save Continuity 174/0, UI 271/0;
  playthrough main dan full PASS sampai ending.
- Bukti: `build/sprint45-iqbal/` (log dan tangkapan layar). Tangkapan layar
  1280x720 dan 960x540 diperiksa dengan vision analysis. Rincian di
  [SPRINT45_IQBAL.md](SPRINT45_IQBAL.md).
- Sisa: paket starter4 tidak tersedia di mesin ini sehingga paritas tes asli
  starter belum diperiksa; verifikasi browser (Web Rust/fallback),
  pointer/touch, dan build WebAssembly belum dijalankan.
- Ambang kompak panel advanced dinaikkan ke 1024x600 agar 960x540 memakai
  tata letak kompak; B1/L2 ikut memakainya pada ukuran tersebut.

## Sprint 04/05 · Bagian Adhiya (2026-12-20)

- Cakupan: B1 Brankas Determinan dan L2 Ruang Cermin, dengan data soal asli
  dari `starter4/game_wasm/src/lib.rs` dan `starter5/game_wasm/src/lib.rs`.
  Lima operasi matriks di `core/math_model/matrix_lab.gd` dan modul
  `rust/src/core/math_model/matrix_lab.rs`.
- Integrasi: `scenes/world/regions/MenaraPrisma.tscn` memiliki marker puzzle
  `vault` (88,56) dan `mirror` (88,120), dengan prop yang sudah tersedia.
  Dekati marker dan tekan F (tombol puzzle pada touch). UI scene
  `scenes/ui/advanced/AdvancedPuzzleRoom.tscn` mengirim sinyal solved setelah
  validasi; controller memeriksa kedekatan dan menyimpan status.
- Kedua panel dapat dimainkan mandiri lewat F5 selama ruang B2–B4, L1 dan
  L3 masih dikerjakan anggota lain. Akses tahap berikutnya ditampilkan
  setelah jawaban valid. Rute dungeon lengkap menjadi integrasi tim selanjutnya.
- `scripts/world/world_state.gd` menambah boolean `vault_unlocked` dan
  `mirror_puzzle_solved` ke world snapshot (quick save dan slot); save lama
  tanpa field tersebut memulai keduanya sebagai false. Simpan dengan K atau
  menu Simpan. Codec stage legacy tetap digunakan.
- F5 dan preset milestone/QA mengaktifkan kedua pintu masuk. Override
  `-- --legacy-matrix-puzzles` mengembalikan tampilan/interaksi Menara lama;
  preset produksi legacy mengikuti `vector_flow/use_matrix_puzzles` (default
  false). Tidak ada artwork sumber baru.
- Validasi terfokus selesai: Cargo Rust 6/6, Godot MatrixLab (Rust aktif dan
  fallback) 34/34. `res://tests/ui/AdvancedPuzzleSmoke.tscn -- --require-rust`
  pada Windows Rust lulus 116/116 di 1280x720 (8 tangkapan layar),
  108/108 di 1366x768 dan 1920x1080, serta 116/116 di 960x540 dengan
  Exploration V2 dan skala teks 150%. Respons benar/salah, penolakan input
  nonfinite, animasi, akses field, reset dan pemulihan slot/quick save diuji.
  Semua save pengujian menggunakan root disposable.
- Build DLL debug Windows dan Rust WebAssembly release berhasil. Ekspor
  Web Rust dan Web GDScript Fallback exit 0; side module Rust hasil ekspor
  identik dengan build terbaru. Log dan bukti visual ada di
  `build/sprint45-adhiya/`. Screenshot 1280x720 diperiksa langsung;
  pada 960x540+150% panel dapat digulir dengan tombol aksi tetap terlihat.
  Peringatan certificate store Windows muncul saat startup di sandbox;
  tidak ada kegagalan pemeriksaan gameplay.
- **Regresi Hermes:** MatrixLab 34/0, Math 274/0, World 567/0, Region
  Layout 671/0, Save Continuity 174/0. Playthrough main dan full PASS hingga
  ending tanpa teleport atau penulisan state. Hasil cocok dengan
  `build/sprint45-adhiya/hermes-regression/SUMMARY.txt`.
- **Browser Hermes (laporan sesi):** di Chromium 1280x720 pada Web Rust
  dengan QA bridge, B1 dan L2 menerima jawaban benar dan menolak
  jawaban salah melalui input panel asli. Brankas terbuka, laser mencapai
  reseptor, progres keduanya tersimpan di IndexedDB, dan status B1
  pulih setelah reload. Preset ekspor dipulihkan byte-exact oleh Hermes.
  Build Web Rust yang dikirim berhasil boot, memuat quick save, membuka
  B1 melalui F dan mengirim jawaban, tetapi bukti visual hasil akhir
  belum diperiksa oleh Hermes.
- **Sisa QA Hermes:** finalisasi bukti B1/L2 pada build yang dikirim,
  uji Web GDScript Fallback, pointer/touch, 1366x768, 1920x1080, 960x540,
  skala teks 100/125/150% di browser, override
  `--legacy-matrix-puzzles` dan preset legacy produksi. Jalur prasyarat
  B2/L3 menunggu pekerjaan Iqbal/Hasan. Server lokal 3201/3202/3203 dapat
  dihentikan setelah QA selesai.
  Rincian fitur dan panduan akses ada di [SPRINT45_ADHIYA.md](SPRINT45_ADHIYA.md).
  Tidak ada commit/push.

## M10.9 · Integrasi combat final (Hermes) — closeout

GodotRust `54da206` dengan seluruh perubahan lokal M10.1–M10.9 dipertahankan.
[Laporan lengkap dan matriks verifikasi](M10_9_FINAL_INTEGRATION.md).

- **Compact 844x390 + teks 150% selesai:** `scripts/battle/v2/battle_interface_v2.gd`
  dan `rust/src/scripts/battle/v2/battle_interface_v2.rs` memisahkan lane
  perintah/timing (kiri), intel musuh (tengah), dan status regu (kanan).
  Command deck menjadi dua kolom pada mode tight; Boost, Serang, Skill, Tangkis
  tidak terpotong atas; skill panel tidak menutupi namaplate; nama, HP numerik,
  weakness, Break, numeric preview dan empat diagram vektor tetap dapat diakses.
  `BattleV2Smoke` 0 kegagalan pada compact150, compact100, 1280x720, 1366x768,
  1920x1080, serta fallback compact150/1280; 75 asersi paritas Rust/GDScript.
  Sebelum/sesudah: `build/m10.9/layout-fix/{before,final-compact150}/`.
- **Phase15Runner selesai:** tes lama memeriksa setelah `_close()` beranimasi
  0,12 s. `tests/ui/run_phase15.gd` sekarang polling penutupan world maksimal 1 s
  tanpa mengubah asersi: 26/0 dua kali, reduced-motion 26/0, exit 0.
- **Combat 312 vs 310 jelas:** `tests/combat/run_tests.gd` baris 76 dan 529
  menambah dua asersi backend hanya pada `--require-backend=rust`; default 310/0,
  `--require-backend=rust` 312/0, `--m107 --require-backend=rust` 185/0.
- **Production Web Rust PASS:** battle normal Pengawas menang (Koin +5, JP +2),
  kembali ke eksplorasi; save UI Slot 1 di Kampung Vektor `(7,6)`, bergerak ke
  `(13,6)`, reload, Continue Slot 1 memulihkan `(7,6)`. Save setelah battle di
  Hutan Titik `(7,2)` berisi 15 koin dan JP +2 setiap regu; reload/load lalu
  re-save ke Slot 2 membuktikan `world`, `party`, `journal` identik. Export final
  yang dibangun ulang diuji boot/restore dengan `backend=rust ... probe=pong`.
  Bukti: `build/m10.9/closeout/production/`.
- **Production Web GDScript Fallback PASS:** Pengawas 50 HP dikalahkan, “Menang!
  +5 koin”, HUD 10→15 koin, kembali ke Hutan Titik `(7,2)`; save UI Slot 1,
  bergerak `(7,6)→(9,6)`, reload, load kembali `(7,6)`. Re-save fallback
  setelah kemenangan tidak diuji karena reset sesi harness; jangan klaim
  persistensi reward fallback. Export final diuji boot `backend=gdscript`.
  Bukti: `build/m10.9/closeout/fallback/`.
- **Windows Rust release PASS:** export release final dibangun ulang dengan DLL
  release dari sumber yang sama; battle normal Pengawas 50→0, victory Koin +5 /
  JP +2, kembali ke Hutan Titik; quick save berisi 15 koin, trainer cleared, JP
  +2 tiap regu. Bukti: `build/m10.9/closeout/windows-final/`.
- **Audio:** gate `scripts/cinematics/audio_director.gd:453` hanya
  `DisplayServer.get_name() != "headless"`; bukan deteksi driver fisik. Normal
  Windows/Web tetap aktif dan menghasilkan PCM nonzero: PCK release 69.120 frame
  peak 0,023816; Web Rust peak 0,396127; fallback 0,461611. Windowed Dummy
  ternyata bisa mixing; headless WASAPI tetap diblokir. Tidak ada perubahan
  perilaku audio yang diperlukan. Log: `build/m10.9/closeout/audio/`.
- **Regresi penuh sebelumnya tetap valid:** world 567, region layout 671, region
  terrain 335922, combat 310, UI 271, modern battle/save/story 39/14/9, save
  continuity 174, RPG core/UI 254/67, parity 23, legacy content 519, pack assets
  475, math 274, cinematics 139/77, Exploration V2 smoke 1280x720 dan
  844x390+150%, playthrough main/full PASS. PerfRunner 159/4 tetap untuk M11.
- **Ekspor final:** Windows debug/release, Web Rust, Web GDScript Fallback di
  `build/m10.9/exports/`; DLL release dan `vector_valley_rust.wasm` identik
  SHA-256 dengan hasil build. Review ZIP diperbarui. Tidak ada commit/push.


## M10.8 · Combat balancing dan parity

GodotRust `54da206` dengan perubahan M10.1–M10.7 dipertahankan.
[Laporan pengukuran](M10_8_BALANCE.md) berisi 63 encounter sebelum dan
sesudah, matriks skill/AP, keputusan Bram, dan batas sampling.
`resources/legacy/items_skills.tres` menurunkan biaya empat mastery.
GameTuning dan rumus tidak berubah. Bram tetap 3 AP dan bonus tekanan +1.
`tests/combat/balance_probe.gd` serta `tests/combat/run_tests.gd`
menambah probe terfokus dan asersi AP mastery pada kedua katalog.

- Windows Rust dan GDScript cocok pada 63 encounter, 69 probe skill
  serta 6 probe Bram. Semua menang; tidak ada mismatch pratinjau.
  Combat 312/278, bos 185/185, RPG 254/254, save 174/174,
  legacy content 519/519, semuanya tanpa kegagalan asersi.
- Edge Rust dan fallback memakai resource M10.8 dalam paket loopback
  dan modul Wasm M10.7 yang sama. Klik Ledakan Resonansi menunjukkan
  biaya 3 AP, damage 35 dan Bakar; AP tersisa 0. Enam encounter
  masing-masing dan probe skill/Bram identik dengan Windows.
- Bukti `build/m10.8/{baseline,after-rust,after-gd}.json`,
  log runner, `browser-{rust,fallback}/browser-report.json` dan
  `items_skills-before.tres`. Tidak ada rebuild Rust. Hermes dapat
  melanjutkan ekspor produksi dan regresi menyeluruh pada M10.9
  setelah persetujuan direktur. Gap audio shutdown dan compact 150%
  tetap terbuka.

## M10.7 · Arus Penjaga

GodotRust `54da206` dengan perubahan M10.1–M10.6 dipertahankan.
`game_tuning.tres` menambah profil encounter jenis 5. BattleState Rust
dan GDScript memperluas formasi ke fase kedua serta menangani transisi
dari parry dan finishing blow pada bos tersebut. `battle_interface_v2.gd`
memperlihatkan fase, pemulihan HP dan sasaran. `battle_vector_v2.gd`
menjelaskan perubahan medan/sumbu dan counterplay.
[Matriks fase](M10_COMBAT_DESIGN.md#m107--arus-penjaga).

- `tests/combat/run_tests.gd` menambah jalur `--m107`. Rust dan
  GDScript masing-masing lulus 185 pemeriksaan, termasuk dua kebijakan
  kemenangan pada HP 145, determinisme, kekalahan dan hadiah,
  regresi M10.4/M10.5 serta replay Penjaga Prisma 568 frame.
  Trace identik di `build/m10.7/{rust,gd}-final.log`. Save Continuity
  Rust lulus 174/174 di `save.log`.
- DLL Windows dibangun dari kode M10.7 dengan rlib gdext 0.5.6 yang
  sudah ada. Wasm baru dibangun offline dengan SDK Emscripten 6.0.12,
  nightly dan gdext 0.5.5 yang terkunci, menggunakan cache M10.5.
  Log `build/m10.7/native-build.log` dan `web-build.log`.
- Windows Rust dan Edge Web Rust menyelesaikan encounter 145 HP dengan
  serangan pembuka 15 HP dan seed 4 melalui Battle V2. API memberi 30
  damage di fase pertama. BISA memberi 22 damage saat Pusaran lalu
  meredamnya lewat Racun. Kedua hasil menunjukkan kemenangan, 15 koin,
  satu klaim hadiah dan +2 JP. Native menggunakan perintah scene,
  Edge mengirim klik actual pada skill/pratinjau kedua fase, lalu
  mengotomatisasi giliran lain melalui perintah scene yang sama.
  Tidak ada perubahan langsung pada HP atau giliran dalam encounter
  demonstrasi. Bukti `build/m10.7/native-final.log`,
  `browser-rust/browser-report.json`, `P1.png`, `P2.png`,
  `projection.png` dan `browser-rust/victory.png`. Wasm teruji
  SHA-256 `c9ee10b733b801f2c2a35f6d0bcbc80e6a5e7541f77ce2f25597893066f0dd92`.
  Paket Web memakai template R6, file M10.7 dan scene battle deterministik.
  DLL debug sebelumnya dicadangkan di `build/m10.7/before-m107.dll`.
- Ekspor produksi penuh, peringatan audio saat keluar, dan layout
  compact 150% tetap terbuka. Review global balance dilanjutkan hanya
  pada milestone berikutnya sesuai arahan direktur.

## M10.6 · Feedback pendidikan

GodotRust `54da206`, perubahan lokal M10.1–M10.5 dipertahankan.
`BattleVectorV2.tscn` dan `battle_vector_v2.gd` menampilkan pengantar
sekali per proses game dengan Paham. Membuka diagram atau menutup
pratinjau juga menutup pengantar. `battle_vector_diagram.gd` menjelaskan
empat operasi dari snapshot aktual. Bonus arah dan sinergi tetap
terpisah dari hasil matematis. Hint mengikuti formasi, kelemahan,
Break dan status yang sedang berlaku. [Matriks feedback](M10_COMBAT_DESIGN.md#m106--cakupan-feedback-pendidikan).

Tes tambahan di `tests/ui/run_battle_v2_smoke.gd` memeriksa pengantar,
dismiss, pembukaan kembali, empat operasi, dan hasil kali titik 5
dengan bonus dibatasi 4. Battle V2 smoke lulus pada desktop 1280×720,
compact 844×390 dengan reduced motion, dan desktop teks 150% dengan
reduced motion. Log `build/m10.6/{desktop,compact,text150}.log`.
DLL Windows dan Wasm M10.5 dipakai kembali karena gameplay Rust dan
fallback tidak diubah. Encounter Windows Rust dengan Arus balik
menampilkan BISA 23 damage dan proyeksi (0,2), kemudian Racun
meredam formasi. `build/m10.6/native-final.log` serta
`introduction.png`, `projection.png` dan `roh-summary.png` merekamnya.
Edge Web Rust menguji keempat mode melalui klik, menutup pengantar
dan mengonfirmasi API pada Lumut Kuncup. Preview dan hasil 27 damage
cocok, Bakar membuka formasi. `build/m10.6/browser-final/browser-report.json`
mengonfirmasi backend dan pemuatan modul Wasm M10.5. Paket loopback
memakai scene dan skrip M10.6 serta encounter deterministik M10.5.
Ekspor produksi penuh dan peringatan audio saat keluar tetap terbuka.
Uji compact 150% (`compact150.log`) menghasilkan tiga kegagalan
geometri yang sama seperti baseline M10.3. Semua asersi feedback lulus.

## M10.5 · Sikap musuh dan counterplay

GodotRust `54da206` dengan perubahan lokal M10.1–M10.4 dipertahankan.
[Matriks musuh](M10_COMBAT_DESIGN.md#m105--sikap-musuh-dan-respons-pemain)
mencakup Kuncup Lumut Liar dan Arus balik Roh Danau. Profil diedit di
`core/tuning/game_tuning.tres`. `battle_state.gd` dan `battle_state.rs`
menggunakan hasil Markov Bertahan yang sudah ada untuk memilih medan atau
sumbu. Efek Bakar, Racun, dan Break membatalkan formasi sesuai profil.
Volume undian, target bergiliran, angka Bram, dan format save dipertahankan.
Battle V2 menampilkan formasi, respons yang tersedia, dan target saat
windup melalui kartu musuh dan pesan yang sudah ada.

- `tests/combat/CombatTestRunner.tscn -- --m105 --require-backend=rust`
  menjalankan subset M10.5 dan regresi M10.4. Gunakan
  `--require-backend=gdscript` di proyek tanpa ekstensi. Keduanya lulus
  101 pemeriksaan. Log `build/m10.5/{rust,gd}-final.log` dan
  `seed-parity.txt` merekam urutan identik untuk seed 4.
- Windows Rust 1280×720 memakai DLL baru dan rlib gdext 0.5.6 tersimpan.
  BISA memberi 23 damage sesuai preview dan Racun membatalkan Arus balik.
  Bukti `build/m10.5/roh-rust.png` dan `native-battle-final.log`.
- Edge Web Rust dan GDScript fallback memakai paket uji loopback dengan
  scene dan skrip M10.5. API memberi 27 damage dan Bakar membuka Kuncup
  pada keduanya. Setiap backend lulus 100 pemeriksaan gabungan M10.4–M10.5.
  Laporan `build/m10.5/browser-{rust,fallback}/browser-report.json`
  memuat hasil. Laporan Rust mengonfirmasi HTTP 200 untuk Wasm baru dan
  `backend=rust` di preview combat. Encounter diatur ke giliran yang
  bisa direproduksi tanpa mengubah jalur produksi.
- Arsip lokal SDK Emscripten dipulihkan lewat
  `node build/rust-stabilization/toolchain/emscripten-direct/extract-fast.cjs`.
  Build Web Rust selesai dengan Emscripten 6.0.12, nightly lokal, dan
  gdext 0.5.5 dari lockfile Web. Untuk mengulang, pakai panduan
  [build Rust](RUST_BUILD.md) dengan target dan registry cache yang ada.
  Log `build/m10.5/web-build.log` mencatat build offline. SHA-256 Wasm
  teruji `25544720d6b78c2a6f29f7fec3283fd392d80d32063e6844bd630b0733b1fcaa`.
- Ekspor produksi penuh, peringatan audio saat keluar, dan tata letak
  compact pada teks 150% tetap terbuka dari M10.2–M10.4.

## M10.4 · Karakter, skill dan job

GodotRust `54da206` dengan perubahan lokal M10.1–M10.3 dipertahankan.
Matriks sebelum/sesudah dan mekanik ada di [desain combat](M10_COMBAT_DESIGN.md#m104--peran-regu-skill-dan-job).
`game_tuning.gd/.tres` menyimpan profil skill dan bonus dua encounter.
`battle_state.gd` dan `battle_state.rs` membedakan bonus proyeksi, daya
sinergi dan tekanan Break. Tekanan tertunda hanya hidup selama serangan.
Rust juga membaca `JobDef` sebagai objek untuk memulihkan skill hasil
belajar dan pemilihan JP pemilik skill. `battle_vector_v2.gd` menampilkan
catatan sinergi pada ringkasan dan mode diagram. Format save tetap sama.

- Tes `tests/combat/run_tests.gd` menambahkan jalur `--m104` dengan
  `--require-backend`. Rust dan GDScript masing-masing lulus 47
  pemeriksaan. Log ada di `build/m10.4/rust-focused.log`
  dan `gd-final.log`. Save Continuity Windows Rust lulus 174/174.
- Windows Rust 1280×720 memakai DLL yang dikompilasi dari sumber M10.4
  dengan rlib gdext 0.5.6 tersimpan. Setelah Lina memakai BISA, TEBAS
  menampilkan proyeksi (3,0) dan bonus Racun +2. Konfirmasi menghasilkan
  21 damage sesuai preview. Bukti `build/m10.4/vektor-rust.png` dan
  `native-battle-final.log`. DLL debug sebelumnya dicadangkan di
  `build/m10.4/before-m104.dll`.
- Edge 1280×720 memakai ekspor fallback R6 yang dipasangi file gameplay dan
  UI terbaru dalam paket uji lokal. Klik menu, pilih HANTAM BESI lalu
  konfirmasi. HP turun dari 65 ke 30 dan gauge berubah 0/3 ke 3/3.
  Laporan dan screenshot di `build/m10.4/browser-evidence/`. Cache
  dependensi Wasm sebelumnya tidak tersedia, jadi smoke ini memakai
  GDScript. Wasm M10.2 tidak diambil sebagai bukti M10.4.
- Lanjutkan verifikasi Web Rust setelah cache toolchain tersedia.
  Ekspor produksi penuh, peringatan audio saat keluar, dan kegagalan
  layout compact 150% tetap terbuka dari M10.2–M10.3. Review balance
  dapat menilai apakah Break satu serangan Bram dengan biaya 3 AP cukup
  berimbang dengan opsi perlindungannya.

## M10.3 · Visualisasi vektor Battle V2

Checkpoint GodotRust `54da206` dengan perubahan lokal M10.2 dipertahankan.
`scenes/battle/v2/BattleVectorV2.tscn` dan `battle_vector_v2.gd` memasang
pemilih opsional di pratinjau Skill. `battle_vector_diagram.gd` menggambar
panah kepala-ke-ekor, S dan kS, sudut R terhadap n, serta proyeksi bertanda
dengan garis bantu. Diagram memakai snapshot combat dan tidak menganimasi
pergantian mode. Cap, rumus, pacing, input serangan dan Rust tetap sama.

- `tests/ui/BattleV2Smoke.tscn` memakai tes yang diperluas di
  `tests/ui/run_battle_v2_smoke.gd`. Empat teks hasil cocok dengan snapshot,
  siklus mode tidak mengubah snapshot, dan konfirmasi skill berjalan.
  Windows Rust dan GDScript 1280×720 lulus. GDScript 844×390 dengan
  `--compact-landscape --reduced-motion` lulus. Pada 844×390 dan 150%,
  ketiga asersi geometri lama juga gagal dengan scene Battle V2 baseline
  tanpa diagram. Asersi tetap dipertahankan.
- Edge Web Rust 1280×720 membuka keempat mode lewat klik dan mengonfirmasi
  API. Pratinjau 30 cocok dengan perubahan HP 65 ke 35. Paket loopback
  memuat scene dan skrip M10.3 dengan Wasm M10.2. Smoke Windows Rust memakai
  DLL M10.2 yang dimuat eksplisit di salinan uji. Tidak ada kompilasi ulang
  Rust maupun uji paritas combat karena perubahan hanya pada presentasi.
- Bukti ada di `build/m10.3/`. Empat gambar dibuat dengan satu Boost
  melalui `res://tests/benchmark/BattleV2Capture.tscn -- --kind=0 --hp=80
  --vector-modes --shot-dir=<path>`. Log utama `windows-rust.log`,
  `native-desktop.log`, `native-compact.log` dan `web-final/browser-report.json`.
- Hermes masih perlu melakukan verifikasi ekspor produksi penuh dan
  reproduksi peringatan audio saat keluar dari M10.2. Kasus compact
  dengan teks 150% tercatat di `compact-final.log` dan
  `baseline-compact150.log`. Belum ada pekerjaan M10.4.

## M10.1–M10.2 · 2026-12-17

Checkpoint pada GodotRust 54da206 dengan perubahan R6 lokal dipertahankan.
Lihat [spesifikasi dan demo](M10_COMBAT_DESIGN.md). GameTuning memetakan
empat ID skill ke dua profil pertemuan. BattleRules dan BattleState di
Rust/GDScript memakai MathRules untuk komponen searah. BattleVectorV2
menampilkan perhitungan dari snapshot. Atur vector_bonus_cap ke 0 untuk
mengembalikan pratinjau dan damage lama. Tidak ada perubahan skema save.

Perubahan mencakup `core/tuning/game_tuning.{gd,tres}`,
`core/combat/battle_{rules,state}.gd`, pasangan Rust di
`rust/src/core/combat/`, visibilitas tiga fungsi di
`rust/src/core/math_model/math_rules.rs`, `scripts/battle/v2/battle_vector_v2.gd`,
`tests/combat/run_tests.gd` dan `tests/ui/run_battle_v2_smoke.gd`.
Status dan kedua handoff diperbarui. Bukti ada di `build/m10/` serta
`Vector_Valley_M10_1_2_Review.zip`.

- Windows Godot 4.8, save terisolasi. Combat 241 Rust / 207 GDScript,
  Math 274, Save Continuity 174, Modern Battle 39 dan Battle V2 smoke
  tanpa kegagalan asersi pada kedua jalur. Smoke Rust 150% juga lulus.
  Tes combat menerima `--require-backend=rust` atau `--require-backend=gdscript`
  dan memeriksa jalur snapshot. Tujuh serangan memberi hasil identik.
- Kompilasi Cargo debug terputus saat membangun dependensi. DLL yang diuji
  berasal dari rustc 1.98.1 dengan kode M10 dan rlib gdext 0.5.6 dari cache
  release R6, ditempatkan di target debug. DLL sebelumnya disalin ke
  `build/m10/before-m10.dll`. Startup melaporkan Rust dan pong. Startup
  terbatas 90 frame dan Save Continuity mencatat dua objek tersisa saat
  keluar. Log verbose startup menunjuk audio `bgm_field_kampung.wav`.
- Edge 159 headless pada loopback. Modul release Web Rust 0.5.5 dibangun
  ulang. Paket uji memakai ekspor R6 dengan skrip/resource terbaru dan
  scene awal khusus untuk masuk langsung ke BattleScene. Klik Skill lalu
  Gunakan pada 1280×720 dan 960×540 memberi 30 damage dari 65 HP pada
  kedua backend. Sebelum perubahan hasilnya 27. Pada 960×540 subset tes
  vektor lulus 86 Rust dan 52 GDScript. Tidak ada perubahan preset QA.
- Hermes dapat mengulang Cargo standar dan ekspor penuh kedua preset Web
  dari menu awal, membandingkan peringatan audio dengan R6, memeriksa
  glif penanda target dan urutan giliran Web yang juga hilang di baseline,
  lalu menguji 1366×768, 1920×1080, teks 125%, kontroler dan sentuhan fisik.
  Berhenti di M10.2 sampai direktur menilai ambang satu serangan dan
  keterbacaan proyeksi.

## R6 Rust final acceptance (2026-12-17)

Continued from the Rust stabilization checkpoint on `GodotRust` (`54da206`).
No migration work was repeated, no M10/M11 work started and no game code was
changed. Godot 4.8 stable came from
`build/rust-stabilization/toolchain/godot/`; QA saves used
`VV_QA_SAVE_ROOT=E:/Hermes/cache/scratch/vv-r6/saves`.

### Acceptance matrix

| Objective | Result | Evidence |
| --- | --- | --- |
| Normal F5 gameplay with Rust + V2 | PASS (F5-equivalent run) | Windowed boot at 1280×720 printed `[VV-RUST] backend=rust entry=VvMain.preview_mode probe=pong` and `[DEV] Interface preview ON`; the earlier editor F5 log is `build/rust-stabilization/logs/f5-entry-runtime.log`. A literal F5 keypress is not automatable here. |
| Fresh M0–M9 playthrough | PASS native / NOT COMPLETED in browser | `PlaythroughRunner` main: 3591 ticks, 5/5 battles won, ending reached. Full: 9958 ticks, 6/6 battles won, ending reached. Both PASS with no teleport or state writes. The continuous browser route is still open. |
| Web Rust in Chrome | PASS | Chromium 158 and Google Chrome 158 ran the harness against a QA-bridge Web Rust export: explore 8/8, actions 12/12, saves 5/5, M9 lighting 3/3, battle lane completed. |
| Web Rust in Firefox | PARTIAL | Playwright/Firefox smoke passed: title state, Enter into the world, real ArrowRight movement (ticks 16 → 62), M opens the V2 menu, `backend=rust`. The full harness matrix was not run in Firefox. |
| Mobile landscape + touch | PASS | 844×390 Chromium context (`isMobile`, `hasTouch`): canvas fills the viewport, touch d-pad tap moved the player x 112 → 117.4. Native `ExplorationV2Smoke` at 844×390: 0 failures. |
| Armed animations + equipment switching | PASS for equipment / PARTIAL for exhaustive animation states | Browser gear preview, cancel, equip, talisman, party member switch, skill learn, merchant purchase and save/load round trip all passed. `BattleV2Smoke` 0 failures and the browser battle lane passed V2 + legacy + compact. M7 armed preview is on by default. |
| M9 lighting, transitions, backgrounds, portraits, puzzles, audio, saves | PASS with caveats | Lighting 3/3 in browser; regional transitions in explore lane and playthrough; battle backgrounds in battle captures; puzzles in playthrough and explore lane; saves 5/5 browser and 174/0 native. Portraits are not separately asserted and audio audibility cannot be checked by an agent. |
| Actual Rust execution, no unexpected fallback | PASS | `backend=rust ... probe=pong` native and web; `tests/parity/run_parity.gd` 23/23. The fallback build reports `backend=gdscript entry=Main._gd_preview_mode` only when Rust is absent. |
| Web GDScript fallback still functional | PASS | QA-bridge fallback export: 12/12 actions, zero page errors, `backend=gdscript`. |
| gdext Web 0.5.5 / Windows 0.5.6 split | REVIEWED - acceptable with the documented pin | See below. |

### Native suites (Rust debug DLL)

Math 274/0, Combat 154/0, RPG core 254/0, RPG UI 67/0, World 567/0,
Save Continuity 174/0, Modern Battle 39/0, Modern Save 14/0, Modern Story 9/0,
Parity 23/0, Pack assets 475/0, Region layout 671/0; Battle V2 smoke and
Exploration V2 smoke (1280×720 and 844×390) reported 0 failures.

Runner notes: UI and battle suites need a real window; under `--headless` they
either hang or lose buffered output at exit. Playthrough, world, math, parity,
save continuity and region suites run headless. `--log-file` is the reliable
capture for runners that hang after printing their summary.

### Browser and device

Browser QA on Web Rust requires a QA-bridge export. `export_presets.cfg` was
temporarily edited to add `qa_bridge` to the `Web Rust` and `Web GDScript
Fallback` presets, exported to scratch, and restored byte-exact afterwards
(sha256 `c9a730f8cb4f5c8735bcdee9c7a3ad72d4ad82a65b91ff02001507a584edfa50`).
Serves used `python tools/serve_web.py --dir <build> --port 320{2,3} --isolate`.

- Chrome/Chromium: all listed lanes passed with zero runtime errors.
- Firefox: Playwright with a fresh profile; the Rust side module loaded and
  gameplay ran. `WebAssembly exception handling 'try' is deprecated` is a
  toolchain warning, not an error.
- Edge: headless Edge lost its render process twice (`Render process gone`)
  before the title state. Chrome and Chromium on the same build are stable, so
  this is treated as an environment/browser-launch issue, not a game defect.
- Mobile: 844×390 landscape with touch emulation. The game's logical viewport
  is 1558×720 (canvas-items stretch, expand), the canvas CSS box fills 844×390.

### gdext version split review

- Windows (`rust/Cargo.toml`): `godot 0.5.6`, feature `api-4-7`.
- Web (`rust/web/Cargo.toml`): `godot =0.5.5`, `api-4-7`, `experimental-wasm`,
  `experimental-wasm-nothreads`, `lazy-function-tables`; `.cargo/config.toml`
  adds the Emscripten side-module link flags.
- Both artifacts loaded and behaved identically in this round (native DLL and
  browser side module), so no incompatibility was observed.
- Risks: two dependency graphs can drift; the exact `=0.5.5` Web pin never
  receives fixes until someone revisits it; 0.5.6 on Wasm32 is blocked by
  gdext issue #1731; the Web build needs the pinned Rust nightly. The debug DLL
  registers 211 classes versus 143 in release (debug-only tool/test helpers),
  which is expected and not a split artifact.

### Worktree notes

- No game code changed. `PROJECT_STATUS.md` and this handoff were updated.
- Side effects from test runs (`assets/world/terrain/terrain-v2.png.import`
  default keys, `evidence/phase13/parity_results.json` CRLF count) were
  reverted with `git checkout --`.
- Nothing committed or pushed.

### Remaining blockers / not verified

1. Continuous browser M0–M9 route; only the native playthrough covers the full
   route end to end.
2. Full Firefox QA matrix (only the smoke path ran).
3. Deployment host headers (`application/wasm`, COOP/COEP) are not verified on
   the real host.
4. Edge headless instability in this shell.
5. Exhaustive per-character armed animation states, NPC portrait assertions
   and audio audibility.
None of these is a confirmed game defect. Danau visual note from the M9
capture review: the HUD says "Cerah" while the water/mist particles read as
rain, and the lighting there looks flat; the bottom-edge shapes are world art,
not clipped UI. Non-blocking, art-direction feedback.

### Recommendation for the default Web release build

Keep `Web Release` (GDScript) as the guaranteed recovery preset. Promote
`Web Rust` to the default playable build once the deployment headers are
confirmed and the continuous browser route passes. The current evidence
supports `Web Rust` as a release candidate: READY WITH NON-BLOCKING GAPS.

### Rerun recipe

```powershell
$godot = 'build/rust-stabilization/toolchain/godot/Godot_v4.8-stable_win64_console.exe'
$env:VV_QA_SAVE_ROOT = 'E:/Hermes/cache/scratch/vv-r6/saves'
& $godot --headless --path . res://tests/world/PlaythroughRunner.tscn -- --plan=full
& $godot --path . res://tests/ui/BattleV2Smoke.tscn --resolution 1280x720
& $godot --path . res://tests/ui/ExplorationV2Smoke.tscn --resolution 844x390
python tools/serve_web.py --dir <qa-bridge-web-rust-build> --port 3202 --isolate
$env:VV_QA_CHROME = 'C:\Program Files\Google\Chrome\Application\chrome.exe'
node tools/v2_browser_qa.mjs http://127.0.0.1:3202/index.html <evidence-dir> explore
```

## Rust stabilization checkpoint (2026-12-16)

Starting point is `GodotRust` at `54da2068f63cb2c5d8fa1a88bb616c77fb6372d5`
in `UniverseSplitter_051_054_057`. The tracked tree was clean before this pass.
The pre-existing untracked review archives were kept. The normal `Web Release`
preset is the recovery baseline. Fresh exports, toolchain files and logs are in
the ignored `build/rust-stabilization/` directory.

- The Windows debug and release executables and both playable Web exports use
  the shared M0–M9 presentation flags. The Web fallback and Rust presets keep
  the browser command bridge disabled. `--legacy` and `--legacy-art` still
  select their original alternatives.
- `core/math_model/markov_chain.gd` and its Rust implementation handle typed
  arrays and integer Variant values. The Rust MathRules fix handles nested
  typed terms. Exploration HUD and vector puzzle fixes preserve the inherited
  bridge and the text-changed signal contract.
- Rust startup probes, native parity, Chrome runtime and save interchange
  evidence are in the [stabilization review](RUST_STABILIZATION_REVIEW.md).
  The independent Web manifest pins gdext 0.5.5 due to the upstream 0.5.6
  Wasm32 alignment failure. See [build and hosting](RUST_BUILD.md).
- Hermes should complete the continuous browser M0–M9 route, verify equipment
  changes and all armed animations, repeat the landscape run in Firefox and
  on mobile, and confirm deployment hosting headers before a default Web Rust
  release.

## M9 HD-2D lighting and atmosphere (2026-12-14)

Implementation is in the original repository on `godot-engine`, based on
`bcc23c1`. M9 is in native review. Normal editor F5 activates lighting alongside
the existing development presentation. `-- --legacy-art` restores the M9-off
appearance. Production settings and export presets retain their existing defaults.
The existing Web QA export can opt in with `?explore2=1&environment8=1&lighting9=1`.

- Eight profiles expose ambient and directional light, projection direction and
  length, local light points and energy, haze, water highlight and actor tint.
  The existing particle controls and quality tiers remain the controls for cost.
- `RegionEnvironment` owns one directional light and one world-space haze layer.
  It reuses the existing regional particle budget and at most three local
  `CrystalLight` instances. Low quality reduces haze and suppresses sun shafts.
  The field keeps its existing canopy and roof fade, actor sorting and contacts.
- Battle V2 shares the field profiles for actor and equipment grading and casts
  shallow projected ellipses from the existing shadow anchors. The authored
  battlefield profile, background presets and gameplay controller keep ownership
  of composition and actor positions. The UI remains outside the lighting pass.
- Main files are `resources/world/region_environment.tres`,
  `scenes/world/WorldPhase9.tscn`, `scripts/world/region_environment*.gd`,
  `scripts/world/world_view.gd`, `scripts/vfx/crystal_light.gd`,
  `scripts/battle/battle_arena.gd`, `scripts/boot/main.gd`, and `autoload/app.gd`.
  New shader `assets/shaders/regional_ground_air.gdshader`. Water uses the existing
  `assets/shaders/hd2d_water.gdshader`. Test runners accept `--lighting9`.
- Existing artwork suffices for this pass. Shadows and water highlights are
  approximations. M7/M8 artwork requests and the M8-W closeout remain open.

### Evidence and Hermes continuation

- Native Godot 4.8 Compatibility. All eight matched field captures at
  1280×720 and the Kampung→Hutan portal passed, including a separate
  `--legacy-art` run. Exploration V2 at 1366×768 passed with zero failures.
  It exercised the HUD, dialogue, completed puzzles and the ground-air
  reduced-motion uniform. Battle V2 at 1280×720 passed with zero failures,
  including win, defeat and return to the field. The 1920×1080 Gua battle
  command and skill picker were captured with lighting on and off. Normal
  windowed editor boot reached the title with preview enabled. Native runs
  printed the environment's certificate-store diagnostic.
- Raw logs and images are in `.godot/m9-review/`. The portable review package
  is `Vector_Valley_M9_Development_Review.zip`. Field image indices 00–07 follow
  the map order in `resources/world/region_environment.tres`.
- A fresh Web QA export ran the focused M9 lane in Edge 159 with NVIDIA
  D3D11/WebGL 2. It passed 3/3 with no captured page runtime errors. Evidence
  is under `.godot/m9-review/browser-hw/`. The Danau entry capture shows
  partial player overlap behind a foreground rock and bush. Verify legibility
  while traversing that spot before adjusting the existing foreground fade.
  Web Release, the other five browser regions and browser battle remain open.
- Review Gua actor and interactable contrast along the whole route, Hutan
  shafts and canopy coverage during camera pan, and Danau/Pelabuhan water
  highlights in motion. Recheck outdoor and indoor battle grades during lunge,
  equipped sprites and VFX with 100%, 125% and 150% text.
- Rebuild Web QA and run the `lighting9` lane below, then validate a separate
  normal Web Release boot with no QA bridge. Finish the M8-W checks against
  the same release architecture. Do regional regression and world
  playthroughs as Hermes QA. Check GPU cost on low-tier Web hardware during
  movement and transitions. Keep the existing budgets and defer M11 tuning.

```powershell
$review = ((Get-Location).Path -replace '\\','/') + '/.godot/m9-review'
$env:VV_QA_SAVE_ROOT = "$review/saves-hermes"
New-Item -ItemType Directory -Force -Path $env:VV_QA_SAVE_ROOT | Out-Null
godot --path . --resolution 1280x720 res://tests/benchmark/M8RegionCapture.tscn -- --lighting9 "--shot-dir=$review/field-hermes"
godot --path . --resolution 1280x720 res://tests/benchmark/M8RegionCapture.tscn -- --lighting9 --legacy-art "--shot-dir=$review/legacy-hermes"
godot --path . --resolution 1366x768 res://tests/ui/ExplorationV2Smoke.tscn -- --lighting9 "--shot-dir=$review/explore-hermes"
godot --path . --resolution 1280x720 res://tests/ui/BattleV2Smoke.tscn -- --lighting9 "--shot-dir=$review/battle-hermes"
godot --path . res://tests/benchmark/BattleV2Capture.tscn -- --window=1920x1080 --region=3 --representative --lighting9 "--shot-dir=$review/battle-gua-hermes"
New-Item -ItemType Directory -Force -Path "$review/web-hermes" | Out-Null
godot --headless --path . --export-release 'Web QA' "$review/web-hermes/index.html"
$env:VV_QA_HW = '1'
node tools/v2_browser_qa.mjs "$review/web-hermes" "$review/browser-hermes" lighting9
```

## Ice and wind movement zones activated (2026-12-14)

The optional ice/wind mechanics were checked against the legacy contract and
activated in the world scene. Movement-only change; no combat, art or save
schema touched; nothing committed.

- Legacy contract (`data/legacy/v1/formulas.json`): ice target speed 1.1 walk /
  1.9 sprint with a 0.1 lerp per frame, and wind tile 3 adds (0.65, 0) px per
  frame. The Godot port used the NORMAL walk/sprint speeds on ice; fixed with
  `ice_walk_speed`/`ice_sprint_speed` in GameTuning (1.1/1.9).
- `WorldPhase9.tscn` now sets on WorldController: `ice_tiles = [2]`,
  `wind_tiles = [3]`, `wind_force = (0.65, 0)` - the legacy tile ids.
- `enter_map()` resets `_ice_velocity`, so momentum never crosses a portal,
  teleport or save load.
- Consequence worth knowing: tile 2 is also Gua's walkable floor, so Gua slides
  under the legacy tile semantics; wind zone tile 3 exists in Gua (27 cells)
  and Reruntuhan (3).
- Verified: movement zone math tests 10/10, new `MovementZoneCheck.tscn`
  integration runner 0 failures (real sliding, decay, wall-normal projection,
  wind push), World suite 567/567, playthrough main PASS (5 battles won,
  ending reached). Web export not re-run.
- Evidence: `Vector_Valley_M8_Terrain_Review.zip` covers the earlier terrain
  work; this movement change has no separate review package.

## M8-A regional terrain transitions Rev1 (2026-12-14)

`Vector_Valley_M8_Terrain_Transitions_Rev1.zip` integrated as sparse visual
overlay layers on top of the existing legacy terrain. No tile id, collision,
water/ice rule, portal, puzzle, NPC or progression data changed; nothing
committed.

- Delivery: six 256x128 RGBA atlases (16x16 cells, 128 slots each), SHA-256
  verified against `metadata/delivery_manifest.json`. The supplied masks are
  a CUSTOM cardinal convention (N=1 E=2 S=4 W=8) plus isolated diagonal
  patches - not Godot terrain peering bits. Metadata copied to
  `assets/world/terrain/m8/<region>.json`.
- Material IDs were resolved from the legacy legend
  (`data/legacy/v1/maps.json`: 0 grass, 1 wall, 2 ice, 5 road, 6 water,
  8 ruins floor, 9 stall, 10 dock, 11 sand) cross-checked against each bank's
  fill colour and the real map adjacency counts. Active banks per region:
  - Danau (2): water6<-bank0, water6<-ice2, ice2<-bank0 (bank3 bank<-dry_bank
    stayed disabled: the dry-bank alias is unresolved)
  - Gua (3): wall1<-floor2, wall1<-damp8, floor2<-damp8, rubble8<-floor2
  - Reruntuhan (4): moss8<-stone5, border1<-moss8, water6<-stone5, water6<-moss8
  - Menara (5): border1<-floor8 only (the full four-bank set traced the
    rectangular platform as a stamped frame; the single inner edge reads
    natural)
  - Pasar (6): grass0<-path5, grass0<-stall9, water6<-path5, path5<-stall9
  - Pelabuhan (7): water6<-sand11, water6<-boardwalk10, water6<-quay5,
    sand11<-boardwalk10
- Tooling: `tools/bake_m8_terrain_transitions.gd` builds one editable TileSet
  per region (`assets/world/terrain/m8/<region>_tileset.tres`) and bakes a
  sparse `VisualTerrain` TileMapLayer into each region scene (deterministic
  cardinal mask, diagonal patch only when the diagonal matches and neither
  adjacent cardinal does, one tile per cell with bank priority). Saved scenes
  are authoritative; `--force` re-bakes.
- Palette adaptation (alpha and mask geometry untouched): each bank's opaque
  fringe is scaled per channel to the ACTUAL neighbour terrain tile colour
  (terrain-v2, region row, under the region ambient CanvasModulate), written
  as `<region>_adapted.png`. This removed the pasted wrong-colour borders.
- Visibility: the baked layer carries `development_preview` metadata;
  `world_view.gd` hides it unless `DevelopmentPreview.candidates_enabled()`,
  exactly like the M7/M8 battle candidates. Editor F5 shows it, production
  exports and headless runs keep the legacy terrain, `--legacy-art` hides it.
- Verified: `M8RegionCapture` before/after at 1280x720 for all eight regions
  (portal Kampung -> Hutan PASS), visual review per region, legacy fallback
  (Menara palette-match pixel count identical to the pre-change capture),
  Region Layout suite 671/671, World suite 567/567. Web export not re-run.
- Remaining defects: Menara maps only one bank; Danau bank3 and several
  semantic aliases (damp floor vs rubble, stone quay, dark border) are
  inferred rather than confirmed; the overlays still repeat the tile grid on
  long straight edges; M8-D optional props are not delivered. M8 is not
  complete.
- Evidence: `Vector_Valley_M8_Terrain_Review.zip`.

## M8-B / M8-C regional battle backgrounds Rev1 (2026-12-14)

`Vector_Valley_M8_Battle_Backgrounds_Rev1.zip` integrated through the existing
`BattleBackgroundPreset` / `BattlefieldProfile` architecture. No Battle V2
redesign, combat rule, M7 character/equipment or M9 lighting change; nothing
committed.

- Delivery: seven 1920x1080 opaque RGBA plates, SHA-256 and paths verified
  against `metadata/delivery_manifest.json`. Sources are 1671/1672x941, so no
  native 1080p detail is claimed (centered fit, nearest, no sharpening).
- Staged essential plates: `assets/battle/vol5/{lake,reruntuhan,menara,pasar,pelabuhan}/landscape_plate.png`.
  Danau binds the plate in the existing `region_02_danau.tres` (far/middle/near
  + matte stay as fallback); `region_04_reruntuhan.tres` ... `region_07_pelabuhan.tres`
  are new and added to `presets` in `BattleBackground.tscn`.
- Visibility: new `BattleBackgroundPreset.landscape_plate_development_only`
  (default false) gated by `DevelopmentPreview.candidates_enabled()` in
  `battle_background.gd`. All five new plates are true, so normal editor F5 and
  `qa_bridge` show them, while headless runs and production exports keep the
  old art; `--legacy-art` / `VV_LEGACY_ART=1` restores it explicitly. Promote
  by setting the export false after approval.
- Fallback fixed while integrating: a plate-only preset used to restore a null
  Far texture when the plate was disabled. It now restores the legacy CombatArt
  backdrop and its original grade, horizon tint and linear filter, so the
  reversible path is pixel-identical to pre-integration outside animated actors.
- Filtering: linear for plates (the accepted Kampung approach). A/B edge energy
  at 1280x720, nearest vs linear: Danau 29.87/26.52, Pelabuhan 34.68/31.23;
  nearest breaks 1 px rigging/lattice lines at the 0.667 downscale. At 1920x1080
  the effective scale is 1.0. Sprites and UI sampling unchanged.
- Verified with `tests/benchmark/M8BattleBackgroundCapture.tscn` at exact
  1280x720, 1366x768 and 1920x1080 windows, regular (kind 0) and boss (kind 4)
  encounters plus the real attack camera frame per region: no edge reveal or
  overscan gap, party left / foe right preserved, HUD readable. Actor feet:
  party 0.784-0.852, enemy 0.830 - inside the requested 0.73-0.91 band, so
  regions 4-7 keep `region_default` and no profile was retuned (Kampung,
  Hutan, Danau, Gua profiles unchanged). Pelabuhan foreground cargo checked on
  2x crops for party and boss: no overlap. Kampung background band is
  pixel-identical before/after.
- Optional Hutan/Gua: not activated. The Hutan candidate is a busier glade with
  weaker place identity; the Gua candidate reads as a different location (mine
  grotto vs crystal citadel) with a bright waterfall band behind the enemy HP
  panel. Neither clearly improves the approved plates, so both stay staged.
- Focused suites: `BattleV2Smoke` 0 failures; Modern Battle 39 checks,
  0 failures.
- Still outstanding: M8-A six essential terrain transition atlases and M8-D
  optional props (not in this delivery), and native-resolution battle plate
  re-exports. M8 is not complete.
- Evidence: `Vector_Valley_M8_Battle_Backgrounds_Review.zip`.

## M8 regional environment composition (2026-12-13)

- Worked in the original `godot-engine` checkout at `feac960`. The region and renderer baseline is under `.godot/m8-review/checkpoint/`. Kept the in-progress M7 character, equipment, NPC and animation files and the early Kampung battle plate as found.
- Editor-first compositions live in the eight `scenes/world/regions/*.tscn` scenes under `Decor/RegionalComposition`. They reuse approved props with collision disabled. `SceneryClearance` clips automatic visual clutter locally while preserving explicit legacy landmarks. The new Marker2Ds are editor anchors for future M9 work. Existing `RegionEnvironment` continues to own the living-world layer.
- `scripts/world/world_view.gd` consumes the authored composition, `scripts/boot/main.gd` enables it for normal editor F5, and the existing QA-only app hook supports `?environment8=1`. The setting `vector_flow/use_regional_composition` falls back to false; `VV_LEGACY=1` keeps the local legacy route. No new collision or gameplay state.
- **Verified:** eight matched 1280×720 native frames via `tests/benchmark/M8RegionCapture.tscn`. The after run checked all authored props were mounted with collision disabled and exercised the real Kampung → Hutan portal. Region Layout suite **671/671**. Compared all eight original scene bodies with the checkpoint and preserved existing entities, terrain and collision data. Native logs show the existing Windows certificate-store diagnostic. Before, after and logs are in `.godot/m8-review/`.
- **Regional progress:** Kampung adds a well and square borders; Hutan frames the current clearing with Vol.7 rock, stump and fern; Danau adds shore and crossing accents; Gua separates wall rocks and crystal clusters; Reruntuhan replaces repeated crystals near the courtyard with stone fragments and an arch; Menara frames the existing approach with pillars and prism accents; Pasar groups merchandiser goods along the lane; Pelabuhan groups cargo and coastal rocks near the quay. These are local composition passes, with broader terrain coverage still open.
- **Battle audit:** Kampung retains its 1920×1080 delivered plate (resampled source), Hutan/Gua retain the coherent 836×470 atlas cells, Danau uses the registered 480×320 Vol.5 stack and join matte. Reruntuhan/Menara and Pasar/Pelabuhan still share the respective legacy plaza and harbor plates. No battle preset was modified in this pass.
- **Next for Hermes:** start with `godot --path . --resolution 1280x720 res://tests/benchmark/M8RegionCapture.tscn -- --shot-dir=<absolute-output>` under disposable `VV_QA_SAVE_ROOT` and `APPDATA`. Add `--baseline` for the legacy comparison. Exercise all portal bearings, real movement near scenery, NPCs and quests, the three puzzle approaches, battle return, and save/load; then run broader regional/world regressions and fresh landscape Web QA with `?environment8=1&explore2=1` and defaults. Full tests and M9/M11 remain deferred.
- Review packages: `Vector_Valley_M8_Development_Review.zip` and `Vector_Valley_M8_Environment_Artwork_Request.zip`. Prioritize terrain transitions and missing dedicated battle plates, then expand the authored districts after approved artwork arrives. Marker nodes are a handoff for M9 placement.

### M8 verification (Hermes, 2026-12-13)

Verifikasi menyeluruh lingkungan M8 terhadap implementasi Codex yang belum di-commit. Tidak ada commit/push, tidak ada perubahan terrain, progression, combat, atau artwork M7.

- **Capture resmi:** `M8RegionCapture.tscn` dijalankan dengan perintah dokumentasi (Godot 4.8, `--resolution 1280x720`, `VV_QA_SAVE_ROOT`/`APPDATA` disposable). Mode setelah-upgrade dan `--baseline` sama-sama PASS: 8 frame region + portal Kampung → Hutan asli.
- **Harness QA fokus (baru, QA-only):** 129 check dengan komposisi ON, 104 dengan baseline, 0 gagal. Mencakup 8 region: gerak 4 arah + collision tanpa tumpang tindih kotak tabrakan, art NPC + satu dialog NPC nyata per region, prop komposisi ter-mount non-collidable di layer aktor ber-Y-sort, minimap (terrain + label HUD), 14 portal dengan spawn yang bisa dipijak, papan arus + 3 modal puzzle buka/tutup, masuk battle dan kembali ke eksplorasi dengan map/posisi utuh, save/load map/posisi/flag, serta art field Kakek dan SpriteFrames pemain M7.
- **Perbaikan terkonfirmasi:** prop dekorasi `LaneFlowers` di Pasar Titik menutupi peti (layer aktor digambar di atas layer prop). Dipindah dari (222,142) ke (254,142) di `Pasar.tscn`; peti kini terlihat. Pemeriksaan clearance ulang: tidak ada prop komposisi yang menghalangi NPC, peti, papan, atau portal di region mana pun. Sumur Kampung tidak menghalangi NPC (NPC digambar di depan); tumpang tindih kecil `ShoreFern` di bahu Anak Vektor dicatat sebagai isu kosmetik.
- **Regresi terfokus:** Region Layout **671/671** setelah perubahan scene, NPC art tests 93/0, M7 candidate runner 0 failures.
- **WebAssembly landscape:** Web QA diekspor dengan template 4.8 bawaan, dijalankan di browser pada 764x429 landscape tanpa error console. Gerak WASD nyata (x 112 → 193.9), dialog NPC terbuka, portrait Kakek dan portrait baru Penjaga Kristal tampil. Server lokal dimatikan setelah selesai.
- **Ketergantungan artwork:** battle plate khusus untuk Reruntuhan, Menara, Pasar dan Pelabuhan; transisi terrain; perluasan distrik setelah art disetujui (lihat arsip artwork M8). M8 **belum** ditandai selesai.
- **Evidence:** `Vector_Valley_M8_Verification_Review.zip`.

## M7 Character Sprite & Animation (2026-12-13, started)

### Recovered state (verified from resources and scripts)

- Per-character battle SpriteFrames live in `resources/characters/
  party_<name>_battle_frames.tres`; field/pack sets are `pack_<name>_frames.tres`.
- Battle animation coverage today:
  - Vektor: battle_idle, cast, defeat, guard, hit, victory (missing attack)
  - Lina: battle_idle, cast, defeat, guard, hit, victory (missing attack)
  - Bram: attack, battle_idle, cast, guard, hit, victory (missing defeat)
  - Sari: attack, battle_idle, defeat, guard, hit, victory (missing cast)
- These are exactly the four Vol.4A states that were rejected earlier. No
  canonical artwork for them exists in the repo, so nothing was fabricated.
- Missing-state handling is graceful: `BattleArena` only calls
  `ActorSlot.set_frames` when `has_frames_animation()` is true, so a missing
  state leaves the actor on its previous (idle) animation instead of freezing
  on a bad frame.
- Equipment attachment infrastructure is complete and editor-driven:
  `BattleEquipmentVisual` resources (equipment_id, frames, behind_body,
  per-animation frame offsets), bound on the ActorSlot as
  `equipment_visuals`, with front/back Sprite2D layers that follow
  `frame_changed`, `animation_changed`, facing flip, scale and anchor.
  `set_equipment_visual_id()` binds a canonical visual independently of stat
  item IDs. No approved equipment artwork exists yet, so every slot attaches
  nothing.
- Artwork request package already exists and covers equipment overlays:
  `Vector_Valley_Equipment_Artwork_Request.zip` (README, request doc, metadata
  JSON, canonical design references, battle idle/attack/cast references and
  the per-character SpriteFrames).

### Implemented this session

- M6 closed out as provisionally accepted; performance debt moved to M11 with
  budgets and assertions untouched.
- M7 audit above; no character artwork was created or replaced.

### Missing artwork (production requests)

1. Vektor attack, Lina attack, Bram defeat, Sari cast - matching the existing
   per-character style, same canvas/anchor as the other battle states.
2. Party field walk/run cycles (pack actor sets) for the four heroes.
3. Optional: guard/hit variations per character beyond the current one each.

### M7.3 candidate animation review (2026-12-13)

`Vector_Valley_M7_Vol4A_Rev2_Candidates.zip` was reviewed as a reversible
preview. Nothing was promoted or replaced; M7 is not complete.

- Staged unchanged in `assets/world/actors/vol4a_candidates/` (4 PNG + 4
  metadata JSON; 512x128, four 128x128 cells, binary alpha, anchor 64,120).
  Reversible candidate SpriteFrames in
  `resources/characters/candidates/party_<name>_battle_frames_candidate.tres`:
  all approved animations plus the candidate (`attack`/`defeat`/`cast` at
  10/10/6/8 fps, non-looping, `candidate_status=pending_visual_and_runtime_approval`).
  Built by `tools/build_m7_candidate_frames.gd` (skips existing files without
  `--force`).
- Preview: `tests/benchmark/M7AnimationPreview.tscn` (F6) shows the approved
  idle beside the candidate at the 157.7 px battle display height; Space
  replays. QA-only gameplay preview: `--m7-preview` user argument or
  `VV_M7_PREVIEW=1`, honoured only in an editor run or a `qa_bridge` export;
  `battle_arena.gd` loads the candidates lazily and otherwise keeps the
  approved resources. No production default changed.
- Capture tooling: `tests/benchmark/M7AnimationBattleCapture.tscn` and
  `tools/m7_3_review.py`.
- Verdicts (all require revision, none rejected): **Vektor attack** - 6-10%
  shorter than idle, sword length/shape changes between frames, cape overlap
  risk; **Lina attack** - bow position/string/arrow pop between frames,
  costume trim drift, largest palette drift; **Bram defeat** - upright frame is
  17.7% narrower than idle with mantle mass loss (height ramp 108->83 and the
  held final pose read well); **Sari cast** - glyph baked into frame 2 over the
  hat brim, double-VFX risk, frame 3 reads as idle, dress/hair drift.
- Passed: binary alpha, cell margins, y=120 baseline; measured frame intervals
  100/100/100, 101/100/99, 167/167/166, 125/125/125 ms; non-looping; attack and
  cast return to idle while defeat holds; foot centre stays near x=64;
  `M7CandidateTestRunner` 0 failures headless (switch OFF) and windowed with
  `--m7-preview` (switch ON); `BattleV2Smoke` at 1280x720 0 failures;
  battlefield probes showed no clipping and no visible over-lunge.
- Not verified: Sari cast and Vektor attack in battle were presentation
  probes, not real combat events (Lina acted first, so her attack was real);
  multi-ally overlap was spot-checked only; no WebAssembly re-export.
- Evidence: `Vector_Valley_M7_3_Animation_Review.zip` (README, report,
  rendered frame captures, GIFs, 2x comparisons, metrics, battle captures, QA
  logs).
- Next for Hermes: when revised strips arrive, replace the staged PNGs, rebuild
  the candidate resources, re-review, and only after Development Lead approval
  merge the animations into the approved `.tres` files.

### M7.3.2 armed battle review (2026-12-13)

`Vector_Valley_M7_Armed_Battle_Candidates.zip` (Rev3) reviewed through the
existing QA-only M7 preview. Still candidates: nothing promoted or committed,
production defaults unchanged, M7 remains active.

- Staged as a distinct revision: `assets/world/actors/vol4a_candidates/rev3_armed/`
  (8 strips + 8 metadata JSON; the Rev2 strips stay untouched in the parent
  folder). Candidate SpriteFrames rebuilt with the armed two-frame battle_idle
  (4 fps loop) plus Rev3 actions; the Rev2 candidate resources are archived in
  `resources/characters/candidates/archive/rev2/`. No approved resource changed.
- Preview: `tests/benchmark/M7AnimationPreview.tscn` (F6) now also captures one
  frame of every unrevised state (guard, hit, victory, defeat, cast, attack) to
  show weapon disappearance. `--m7-preview` / `VV_M7_PREVIEW=1` remains the
  explicit QA-only F5 switch.
- Decisions: **Bram accept** (height and mass match the approved idle, shield
  consistent, collapse reads, final pose held); **Vektor revise** (attack frame
  2 foot centre x=60.2 instead of ~64, right edge at the cell boundary, minor
  sword drift); **Lina revise** (bow shape/string/arrow not continuous);
  **Sari revise** (staff consistent and no baked glyph, but the armed idle
  changes costume colour blocking, hair and eyes versus the approved design and
  cast frame 3 is ambiguous).
- Weapon disappearance: every unrevised state still has no weapon -
  Vektor cast/defeat/guard/hit/victory, Lina cast/defeat/guard/hit/victory,
  Bram attack/cast/guard/hit/victory, Sari attack/defeat/guard/hit/victory.
  The weapon pops out and back on every transition. Requested in
  `docs/ASSET_PRODUCTION_REQUESTS.md` section 13.
- Baseline: all eight Rev3 strips reach y=120 while the approved resources
  anchor at y=119 (`anchor_margin` 8), so they render ~1.2 px lower; a 1 px
  upward re-export is requested.
- Passed: 128x128 cells, binary alpha, margins, idle loop, action timing
  (measured 100/100/100, 100/100/100, 166/167/166, 125/125/125 ms), return to
  armed idle, held defeat, armed idle heights matching approved (100/100/108/97),
  no weapon overlap in the 1280x720 formation; `M7CandidateTestRunner` 0
  failures headless (switch OFF) and windowed with --m7-preview (switch ON);
  `BattleV2Smoke` 1280x720 0 failures.
- Not verified: every state transition inside a live battle (preview captures
  the ActorSlot transitions; battle captured Lina's real attack and Bram's real
  HP-delta defeat), WebAssembly rendering. No comprehensive regression or
  performance run in this pass.
- Evidence: `Vector_Valley_M7_3_2_Armed_Battle_Review.zip`.
- Next for Hermes: integrate the armed versions of the 20 unrevised states when
  delivered, re-run the transition captures, then request Development Lead
  promotion only when no state loses its weapon.

### M7.3.4 complete armed review (2026-12-13)

`Vector_Valley_M7_Complete_Armed_Candidates.zip` (Vol.4B-4E, 28 strips / 88
frame slots) reviewed through the same QA-only M7 preview. Still candidates:
nothing promoted or committed, production defaults unchanged, M7 not complete.

- Staged as a separate revision: `assets/world/actors/vol4a_candidates/rev4_complete_armed/`
  (28 PNG + 28 metadata JSON). The Rev2 and Rev3 strips remain untouched; the
  Rev3 candidate resources are archived in
  `resources/characters/candidates/archive/rev3_armed/`.
- Candidate SpriteFrames rebuilt with all seven armed states per hero
  (battle_idle 2f/4fps loop, attack 4f/10, cast 4f/8, guard 2f/6 loop,
  hit 2f/8, victory 4f/8, defeat 4f/6) from the delivered metadata. The four
  previously accepted anchor-fixed strips (Vektor/Lina/Bram idle, Bram defeat)
  are byte-identical to the delivery hashes. No approved resource changed.
- Baseline: all delivered frames have their lowest opaque pixel at y=119, so
  the existing `anchor_margin` 8 is correct and no vertical correction was
  applied.
- Per-state matrix (28 entries) in the review ZIP. Summary: 10 accept,
  18 revise, none rejected; Sari attack and hit are provisional reuses from
  other atlas slots. Main defects: Vektor attack frame 2 foot centre x=52.7
  (others ~65), inconsistent sword geometry, light edge fringe on
  hit/victory/defeat; Lina bow string/arrow unreadable and her defeat reads as
  idle; Bram shield emblem/rim drift by state and victory is taller/thinner
  than idle; Sari attack reads weakly.
- Weapon continuity: every one of the seven states now resolves to armed
  textures, so the previous weapon-disappearance transitions are eliminated in
  preview. The preview captures armed idle -> each other state -> armed idle.
- Passed: 28 strips / 88 slots, 128x128 cells, binary alpha, margins, y=119
  baseline, delivered fps/loop, action playback, return to armed idle, held
  defeat; `M7CandidateTestRunner` 0 failures headless (preview OFF) and
  windowed with `--m7-preview` (preview ON); `BattleV2Smoke` at 1280x720 0
  failures; battlefield idle shows no weapon overlap, all four grounded and
  readable.
- Not verified: every state transition inside a live battle (preview covers
  the ActorSlot path; battle captures Lina's real attack and Bram's real
  HP-delta defeat, the rest are labeled presentation probes); WebAssembly
  export. No comprehensive regression or performance run.
- Evidence: `Vector_Valley_M7_3_4_Complete_Armed_Review.zip`.
- Next for Hermes: apply the requested per-state fixes, rebuild the Rev5
  candidates, re-run the matrix and transitions, then ask for Development Lead
  promotion only after explicit approval.

### M8 early - Kampung battle background clarity (2026-12-13)

`Vector_Valley_Kampung_Battle_Background_Rev1.zip` integrated through the
existing landscape preset/cover path. No battle UI, combat or character change;
all M7 candidates preserved; M7 remains active.

- Root cause found: the Kampung background was three 480x320 PNG layers
  drawn to cover a 1280x720 arena (2.67x upscale at 720p, effectively 4x at a
  1080p window once the canvas_items stretch is included). Imports are lossless
  with no mipmaps, there is no background shader (only Grade/Horizon tint
  overlays), and the landscape camera path does not move the background. The
  softness is missing source resolution, not compression or a shader.
- Integrated: `assets/battle/vol5/kampung/landscape_plate.png` (1920x1080,
  opaque RGBA, nearest-resampled from a 1672x941 source - no native 1080p
  detail) assigned via `region_00_kampung.tres`. `far/middle/near` stay
  assigned as the reversible old-art fallback, and the new
  `landscape_plate_enabled` export (default true) restores them when false.
  `battle_background.gd` now also restores those layers when the plate is
  disabled at runtime, so the override is real.
- Filtering: linear kept for the plate. At 1280x720 the plate is a 1.5x
  downscale and nearest breaks 1 px lines (windmill lattice, fence rails, roof
  ridges) with irregular stair-steps; linear is cleaner without visible shimmer
  in stills. At 1920x1080 nearest and linear are pixel-identical in the
  background region (plate is 1:1). Sprite/UI sampling unchanged.
- Verified: 1280x720, 1366x768 and 1920x1080; regular enemy (kind 0) and
  Pengawas boss (kind 3); attack camera frame with no revealed edge, black bar
  or overscan gap; party left / foe right; both sides grounded inside the
  plate's ground band (feet at 0.81/0.83, band 0.73-0.91) so no profile change;
  HUD readable. `BattleV2Smoke` at 1280x720: 0 failures.
- Remaining limitations: the plate is a 1920 upsample of a 1672x941 source;
  1366x768 combines a 0.71 plate downscale with the 1.07 canvas stretch, so it
  is inherently a little softer than 1080p; party contact shadows are weak
  (pre-existing); other regions still use their old layers.
- Evidence: `Vector_Valley_Kampung_Background_Review.zip`.

### Armed battle preview enabled by default (2026-12-13)

`--m7-preview` is no longer required: `BattleArena` uses the latest complete
armed candidate SpriteFrames automatically in editor and `qa_bridge` runs.
`--legacy-art` (or `VV_LEGACY_ART=1`) restores the approved unarmed artwork;
headless runs and production exports keep the approved set.

- Resolution happens per `BattleArena` instance from the process arguments and
  build features; nothing is stored in saves, so the armed set persists across
  encounters, scene transitions and save/load.
- Future approved revisions appear automatically once the candidate resources
  in `resources/characters/candidates/` are rebuilt with
  `tools/build_m7_candidate_frames.gd`.
- Verified: `M7CandidateTestRunner` headless OFF, windowed default ON,
  windowed `--legacy-art` OFF - all 0 failures; `BattleV2Smoke` at 1280x720
  with the armed default: 0 failures (44 PASS); a world-driven Kampung battle
  shows all four Hero slots on armed frames (Hero1 attack) over the new
  landscape plate; `Main.tscn` boots 180 frames, exit 0.
- Representative captures and the smoke log: `evidence/m7_armed_default/`.
- Permanent policy recorded in `AGENTS.md` ("Visibilitas fitur pengembangan").

### M7.5 equipment visual preview (2026-12-13)

`Vector_Valley_M7_Equipment_Rev1.zip` integrated through the existing
`BattleEquipmentVisual` / `ActorSlot` attachment path. Still candidates: no
canonical artwork or stats changed, M7 not complete.

- Staged: `assets/world/actors/vol4a_candidates/rev4_equipment/` (8 atlases
  512x896, 176 overlay frames + metadata). Built by
  `tools/build_m7_equipment_visuals.gd` into eight editable resources at
  `resources/characters/equipment_<hero>_{daya,jubah}.tres` (embedded
  SpriteFrames, AtlasTexture regions, seven states with the base frame counts,
  fps and loops, front layer, zero per-frame offsets).
- Assigned on Hero0-Hero3 in `BattleScene.tscn`; `BattleArena` already maps
  `BattleState.equipment` (filled from `PartyState.equipped`) to
  `equipment:<id>`: 1 Lencana Daya, 2 Jubah Pelindung, 0 none.
- `BattleEquipmentVisual.target_frames` was added and checked by ActorSlot, so
  overlays only draw on the exact Rev4 candidate body and hide on the legacy
  unarmed resource or a future revision. Class weapons stay part of the base
  frames, independent of stat equipment.
- Source hashes verified before binding: all 56 unique state hashes match the
  staged Rev4 strips. Overlay frame index always equals the base frame index
  (no independent clock); runtime log examples: Lina attack f3 -> region
  (384,128), Bram defeat f3 -> region (384,768).
- Visible in normal editor F5 whenever the item is equipped (no flag); the
  existing `--legacy-art` and production defaults are preserved.
- Focused QA: `M7CandidateTestRunner` headless 0 failures (176 frames, hash
  chain, mapping, sync, unequip and legacy hiding); `BattleV2Smoke` at
  1280x720 0 failures.
- Remaining visual defects: Bram's badge lands on the shield/forearm in the
  held defeat pose and reads misplaced; Lina's cloak has a small gap at attack
  frame 3; Sari attack/hit body sequences are still provisional (deferred to
  M7.9). The equipment UI button path was not driven manually, but it calls the
  same `PartyState.equip()` and battle bind verified by the captures.
- Evidence: `Vector_Valley_M7_5_Equipment_Review.zip`.

### M7.6/M7.7 Vektor field walk/run (2026-12-13)

`Vector_Valley_M7_Vektor_Field_Rev1.zip` integrated for the single
player-controlled field character (Vektor). No other character, movement speed,
collision, camera or combat rule changed; M7 not complete.

- Staged: `assets/world/actors/pack_candidates/m7_vektor_field/` (walk/run
  384x384 atlases, 96x96 cells, rows down/left/right/up). Built by
  `tools/build_m7_field_frames.gd` into
  `resources/characters/candidates/pack_vektor_frames_candidate.tres`: the
  approved idle/breath animations are copied unchanged, walk_<dir> at 7 fps and
  run_<dir> at 11 fps, 4 frames each, looping, 96x88 regions (baseline y=87).
- `world_view.gd` now selects idle/walk/run from the real movement state and
  uses the dedicated run animation with `speed_scale` 1.0 (the old 1.35 sprint
  multiplier remains only for the legacy fallback). Moving state is held for
  0.2 s so it cannot flicker between walk and idle between physics ticks.
- Fixed a pre-existing bug: the player AnimatedSprite2D was assigned an
  animation but never played on first load, so the idle/breath was frozen until
  the first movement. It now plays only when stopped, never restarts per tick.
- Reversible: `DevelopmentPreview` is the shared gate (editor/qa_bridge ON,
  headless/production OFF, `--legacy-art` or `VV_LEGACY_ART=1` restores the
  approved frames). The approved `pack_vektor_frames.tres` is unchanged.
- Verified with `tests/benchmark/M7FieldCapture.tscn` driving the existing
  `external_mask` QA hook: walk and run captured in all four directions,
  measured run ~91 ms/frame (11 fps) and walk ~143 ms/frame (7 fps), sprint
  release run -> walk -> idle, blocked movement leaves the position unchanged
  and plays idle, NPC dialogue opens facing the NPC, portal round trip
  0 -> 1 -> 0. Source frame pairs differ substantially (walk 1805-2336,
  run 1906-2570 changed px), so the cycles are distinct poses.
- Remaining: leg alternation is subtle at field scale, front/back cycles may
  repeat the leading leg (supplier note), possible foot sliding because stride
  is not matched to the unchanged movement speed, and hair/cape drift from the
  canonical idle. `M7CandidateTestRunner` 0 failures in headless, windowed and
  `--legacy-art` modes; `BattleV2Smoke` 1280x720 0 failures.
- Not verified: real keyboard play (driven through the existing external_mask
  hook), save/load persistence of the field state, and regions other than the
  0 -> 1 -> 0 portal trip.
- Evidence: `Vector_Valley_M7_6_7_Field_Review.zip`.

### M7.8 persiapan artwork NPC (2026-12-13)

Paket permintaan artwork NPC disiapkan dari data proyek yang asli. Tidak ada
artwork yang dibuat/diganti, tidak ada NPC baru, mekanik, perubahan combat,
kandidat animasi field, redesign UI, benchmark atau commit.

- **Inventaris:** 33 instance NPC di 8 region (32 nama speaker unik; `Musafir`
  dua kali) dari `entities.json` / `dialogues.json` / `maps.json`. Marker entity
  di `scenes/world/regions/*.tscn` cocok persis (Kampung 10, Hutan 3, Danau 1,
  Gua 2, Reruntuhan 2, Menara 1, Pasar 6, Pelabuhan 8).
- **Artwork yang ada:** 8 archetype high-res bersama (`npcs.png`, 1774x887,
  grid 4x2), 8 variant low-res (`npc_pixel.png`, 384x256, 32x32, 4 arah x 3
  frame), dan 1 portrait NPC (`kakek.svg`). Tidak ada NPC dengan desain field
  individual; 33 NPC memakai 8 desain.
- **Paket:** `Vector_Valley_M7_8_NPC_Artwork_Request.zip` di root proyek
  (57 entri, 7,2 MB): inventory + priority matrix, PNG kanonik, contact sheet
  per region, screenshot 1280x720 asli (gameplay, dialog ber-portrait dan tanpa
  portrait, puzzle), spesifikasi teknis, nama file + jalur integrasi, dan JSON
  metadata per aset.
- **Jumlah aset yang diminta: 29 file untuk 21 NPC** - 9 field idle + 20
  dialogue portrait. P0: 9 NPC (Kakek Vektor field saja; portrait kanoniknya
  dipertahankan), P1: 12 portrait, P2: 12 NPC tetap memakai artwork sekarang.
- **Kontrak teknis:** field idle 48x48 RGBA, kaki di baris y=47, tampil 24 px
  dengan NEAREST (skala 0.5 tepat); portrait 512x640 RGBA, slot UI 76x76
  (desktop) dan 47x47 (compact) dengan KEEP_ASPECT_CENTERED (tampil efektif
  61x76 / 38x47), di-bind lewat `speaker_portraits` di
  `scenes/ui/v2/ExplorationDialogue.tscn` memakai nama speaker persis.
- **Temuan:** tidak ada SpriteFrames NPC (NPC = Sprite2D statis); grid
  `npcs.png` tidak integral (443.5 -> 443 px di `CombatArt.texture_at`); art
  443 px di-nearest-downscale ke 24 px; frame walk low-res tidak pernah
  diputar; nama `Musafir` duplikat adalah risiko kunci portrait; Exploration V2
  (satu-satunya UI ber-portrait) default nonaktif di build produksi.
- **Validasi:** `ExplorationV2Smoke` 0 failures sambil menghasilkan capture;
  capture dialog Kakek (portrait tampil) dan Anak Vektor (slot kosong) pada
  1280x720; ZIP lolos `testzip`, 4 entri JSON ter-parse.
- **Berikutnya untuk Hermes:** tunggu keputusan Development Lead atas priority
  matrix, lalu integrasikan portrait ke `ExplorationDialogue.tscn` dan lookup
  field per `stable_id` setelah aset P0 dikirim.

### M7.8 integrasi artwork NPC (2026-12-13)

`Vector_Valley_M7_NPC_Rev1.zip` diintegrasikan. 29 aset kandidat (9 field idle
P0 + 20 portrait) untuk 21 NPC; 12 NPC P2 dan portrait kanonik Kakek tetap
memakai artwork lama. M7 belum selesai.

- **Verifikasi delivery:** 29/29 SHA-256 cocok dengan
  `metadata/delivery_manifest.json`, 29 stable ID ada di `entities.json`, 20
  speaker key ada di `dialogues.json`, tanpa kunci duplikat (`Musafir` tidak
  diberi portrait).
- **Aset terpasang:** `assets/world/actors/npc/<slug>_field.png` (48x48) dan
  `assets/ui/portraits/npc/<slug>_portrait.png` (512x640).
- **Resolusi field:** `WorldVisuals.npc()` mencari override per stable ID
  (`npc:<region>:<index>-<slug>`) sebelum sheet `npcs.png` bersama. 9 P0 dapat
  art sendiri; P1/P2 tetap archetype. Tetap Sprite2D statis, tinggi 24 px,
  contact shadow, posisi dan interaksi tidak berubah.
- **Portrait:** dictionary baru `candidate_speaker_portraits` di
  `ExplorationDialogue.tscn`; `portrait_for()` memakainya hanya saat gate
  development aktif. Kakek tetap di `speaker_portraits` (`kakek.svg`), Musafir
  tanpa portrait, dan fallback tanpa portrait tetap bekerja.
- **Gate:** `DevelopmentPreview.candidates_enabled()` - ON di F5 editor/
  qa_bridge, OFF di headless/produksi, dan `--legacy-art`/`VV_LEGACY_ART=1`
  mengembalikan artwork lama.
- **Tes fokus:** `tests/assets/run_npc_art_tests.gd`, 93 check di tiga mode
  (headless fallback, windowed candidate, windowed legacy) - 0 failures.
- **Capture 1280x720 (28 + 3 legacy):** 9 field P0, 13 dialog (semua speaker
  diverifikasi lewat log), 2 compact 480x720, shop Pedagang Titik, dan side
  quest Bantu. Semua NPC resolve ke path yang benar.
- **Sisa isu (M7.9):** identitas 24 px lemah untuk Juru Catat dan pasangan
  berpalet mirip (Penjaga Kristal/Murid Prisma, Juru Gema/Pedagang Titik);
  portrait 47 px marginal untuk beberapa karakter; portrait hasil upscale,
  bukan native 512x640, dan gayanya lebih detail daripada portrait vektor
  kanonik; beberapa sumber menyentuh tepi sel.
- **Tidak diubah:** UI dialog, combat, battle/equipment art, performa. Tidak
  ada commit/push.
- **Evidence:** `Vector_Valley_M7_8_NPC_Review.zip`.

### Field vector features - Opsi Tantangan Bab 3 (2026-12-13)

Implemented from the Chapter 3 challenge table on top of the merged jobsheet
work. No other character, combat rule or save schema changed.

- Trainer patrol (Opsi 2): trainers now walk between `patrol.a` and
  `patrol.b`. The phase is derived from the global tick in
  `WorldController.trainer_position()` / `trainer_direction()`, so the actor
  sprite, the minimap dot and the encounter FOV cone all use the same
  position and the same normalized direction. No extra save state.
  `@export var trainer_patrol_speed := 0.9` px/tick.
- Facing/velocity vector (Opsi 4): implemented, then removed at the user's
  request (the overlay near the head was unwanted). PlayerActor.tscn and
  world_view.gd no longer carry it.
- Coordinate readout: the HUD minimap panel shows "Posisi: (x, y)" in tile
  coordinates below the weather line (`show_coordinates` export in hud.gd).
  Useful for navigating to authored spots such as the basis bridge at
  Hutan tiles (118,137)-(128,138), board at (117,138) / pixel (1880,2216).
- Ice and wind zones (Opsi 1 & 3): `WorldController` has `ice_tiles`,
  `wind_tiles` and `wind_force` exports (all empty by default, so every legacy
  map keeps its exact old movement). On ice the player keeps momentum, and a
  blocked axis is removed with a wall-normal projection so the slide keeps its
  tangential speed; wind adds a constant force to the intended motion. The
  math lives in `PlayerMover.with_wind()`, `ice_velocity()` and
  `project_on_normal()`. No map was repurposed as an ice puzzle yet: tile 2/3
  are already normal map content, so opting a region in needs a map design
  decision.
- Verified: `tests/world/run_tests.gd` 567 passed, `run_region_layout_tests.gd`
  671 passed, new `tests/world/run_movement_zone_tests.gd` 0 failures,
  `M7CandidateTestRunner` headless 0 failures. Field capture shows the trainer
  at map1 moving from (104.4,72) to (160.2,72) with its direction flipping at
  the endpoint.
- Still missing from the jobsheet audit: slime capture/collection (Bab 5) and
  the WASM build + SQLite migration (those belong to the separate Rust starter
  project, not this Godot repository).

### Remaining work

- Integrate the four missing battle states as soon as approved files arrive
  (replace the corresponding animations inside the existing `.tres`; no code
  change should be needed).
- Attach approved equipment overlays through `equipment_visuals` once the
  request package returns; verify frame sync in `BattleV2Smoke`.
- Verify exploration animation once party field sets are delivered.

## M6 Game Feel, Audio & Living World (2026-12-13, in progress)

### Closeout (provisional acceptance)

- M6 is provisionally accepted as functionally complete for continued
  development. Performance optimization is deferred to M11 by the Development
  Lead's decision; the M6.11 dependency-graph optimization is not started.
- **Performance is NOT passing.** The budgets and assertions are unchanged:
  PerfRunner world load is 434.7-965 ms (median 723; 500 ms budget) and world
  ready 1033-1386 ms (median 1139; 1000 ms budget), with battle load 645.3 ms.
  The pre-M6 checkpoint also fails (load median 575, ready median 1014). The
  confirmed bottleneck is GDScript compilation of the shared world graph; M6's
  own scripts add ~155 ms of isolated compile. Full evidence is in
  `Vector_Valley_M6_Game_Feel_Review.zip` (performance/M6_PERF_SUMMARY.txt).
- Deferred with the performance debt: HD-2D ground haze and depth separation
  (M9), distinct per-surface footstep samples and per-region BGM variants
  (art/audio production), chimney/house props for village smoke.
- Recovery checkpoints preserved: `refs/checkpoints/m6-start` and
  `refs/checkpoints/m6-perf-start`.

### Checkpoint

- Recovery checkpoint of the working tree (tracked + untracked) is the dangling
  commit `refs/checkpoints/m6-start` (`0cfd7ca`); HEAD stays `081b157` and
  nothing is committed or pushed.
- Existing user modifications are preserved.

### Implemented and verified (provisional acceptance)

- **Character feel (M6.1, partial).** `pack_actor.gd` no longer restarts the
  animation on every setter; sprint raises animation speed only. The nearby NPC
  turns toward the player while targeted, and the player faces the NPC during
  dialogue as a presentation-only override (`world_view.gd`).
- **Terrain-aware footsteps (M6.3).** New `FootstepSurface` /
  `FootstepSurfaceSet` resources and `resources/world/footsteps.tres`
  (grass, dirt, stone, wood, sand, ice). `world_proof.gd` reads the tile under
  the player; blocked movement and idle produce no step. All surfaces reuse
  the single approved `sfx_footstep.wav` with distinct pitch/volume/cadence -
  there are no distinct per-surface samples yet.
- **Audio (M6.3/M6.4).** Six new original deterministic ambience loops
  generated by `assets/audio/generate_audio.py` (lake, cave, ruins, tower,
  market, harbor; existing WAVs stay byte-identical). `AudioDirector` now has
  per-region ambience, dual-player BGM/ambience crossfade and a semantic cue
  table with 60 ms duplicate suppression. `AudioService` maps all eight
  regions and exposes `cue()`. Hooks: portal, NPC dialogue, clue/quest,
  victory/defeat, puzzle open/close/correct/wrong, menu open/back/confirm/
  select (legacy and V2).
- **Presentation (M6.5-M6.7, partial).** Queued animated toasts, short screen
  fade on portal/battle exit (skipped under reduced motion), puzzle diagram
  head-to-tail chain + resultant after solving, verdict colouring, pulse ring
  and angle-in-degrees label, smooth puzzle close.

### Verification so far

- World suite 506 passed / 0 failed; cinematic audio data 139/0;
  cinematic/audio scene tests 77/0; WorldPhase9 boots headless cleanly.
- `ExplorationV2Smoke` has three failures (shop buy reachability, shop
  purchase, touch-up button). The same three fail on the pre-M6 checkpoint
  worktree, so they are pre-existing, not M6 regressions. Landscape shop and
  touch input still need investigation; portrait stays deferred.

### RegionEnvironment visual proof (P0, resolved)

- **Root cause:** `RegionEnvironment` was a direct child of `WorldView` at
  `z_index = 0`, while the region's authored `VisualTerrain` is an opaque
  TileMapLayer at `z_index = 1` (props 2, actors 3, foreground 10). The
  living-world layer drew behind the entire opaque map. This was not a capture
  artifact: tinting `WorldView` changed ~904k pixels, tinting the base
  `Terrain` layer changed none (the visible terrain is the authored visual
  layer), and a magenta child under the environment node was invisible.
- **Fix:** `RegionEnvironment` is `z_index = 9` in `WorldPhase9.tscn` (above
  actors, below the foreground canopy); glows are `z_index = -5` relative
  (effective 4) and are sorted nearest-first so the three-glow cap keeps the
  lamps around the player.
- **Verified with rendered frames:** enabled/disabled captures differ only at
  scattered particle/glow points (865 px in the first A/B, 1464 px in the
  sequential capture), three sequential frames per region differ (particle
  motion), and an authored magenta glow at the player proved the light quad
  renders in-world. A temporary probe also proved `AmbientParticles` follow
  the camera without restarting (`set_view_area` replaced the rebuilding area
  setter).
- Evidence: `Vector_Valley_M6_Game_Feel_Review.zip`.

### Field VFX, performance and Web QA

- `FieldVfx` (bounded one-shot CPU particle bursts, max 8, self-freeing,
  reduced-motion aware) is bound by `WorldView`: movement dust every 9 px of
  real travel, portal burst on portal use, quest burst on clue and battle win.
- `tests/benchmark/M6EnvironmentCapture.tscn` writes sequential regional
  frames plus the environment A/B pair.

### M6.10 performance recovery (measured)

Controlled baseline: same Godot 4.8 binary, headless, Compatibility, fresh
process per sample, interleaved between this tree and the pre-M6 checkpoint
worktree, loading `world_phase9.gd` through `ProfileWorldLoad --mode=one`.

| Tree | Samples (ms) | Median | Range |
| --- | --- | ---: | --- |
| Pre-M6 checkpoint | 746.5, 713.7, 876.3, 756.8, 761.4, 738.6 | 746 | 714-876 |
| Current (M6) | 1087.6, 846.3, 818.4, 1352.2, 1316.0, 1161.9, 1406.6, 1092.6, 999.3 | 1092 | 818-1407 |

- The M6 increment is real but noisy: +70 ms overlap case, +346 ms median
  delta. Isolated compile cost of the new M6 scripts sums to about 155 ms
  (`region_environment` 60, `ambient_particles` 34, `field_vfx` 21,
  `water_vfx` 20, `crystal_light` 13, `footstep_surface_set` 7).
  `world_view.gd` alone went 97 -> 177 ms after M6.
- The graph is dominated by pre-M6 scripts: `world_proof.gd` 1014 ms total,
  `world_controller.gd` 378, `rpg_session.gd` 230, `battle_controller.gd` 137,
  `world_state.gd` 110, `vf_data.gd` 47 (each isolated). The M2 finding still
  holds: GDScript compilation, not scene assets, is the cost
  (`world_phase9.gd` 1651 ms cold, then every part 0 ms, world scene 20 ms).
- PerfRunner world samples: pre-M6 load 524.2/670.8/575.3 (median 575) ready
  1013.9/1126.7/947.6 (median 1014); current load 631/758/740/965/706/434.7
  (median 723) ready 1144/1033/1386/1219/1077/1134 (median 1139). The final
  run measured load 434.7 ms (inside 500) but ready 1133.5 ms (over 1000),
  and battle load 645.3 ms.
- No speculative micro-optimizations were applied: the living-world apply is
  cached per view/map and the per-region build is a handful of nodes
  (lifecycle test proves no accumulation). Meeting the ready budget needs the
  RPG/battle subtree lazy-loaded or the budgets renegotiated; that is the
  next action.

- Web QA build exported and smoke-tested in the browser: village rendered,
  a real held key moved the player x=112 -> 149.8 at 64 fps, the environment
  reported `map=0 preset=leaves particles=6 glows=3`, no console errors.
- `ExplorationV2Smoke` windowed at 1280x720: **0 failures**. The headless run
  still reports 3 failures (shop buy reachability, shop purchase, touch-up
  button) that are identical on the pre-M6 checkpoint - a headless-only
  environment difference, not a landscape layout defect.

### Still open in M6

- Camera polish was reviewed as already solid (look-ahead, settling, pixel
  snapping, reduced-motion snap) and left unchanged.
- HD-2D lighting foundation (M6.9) is partial: regional ambient colour, local
  glows and the existing atmosphere gradients are in; ground haze and depth
  separation are deferred to M9 rather than adding a post pass now.
- Missing assets are listed in `docs/ASSET_PRODUCTION_REQUESTS.md`: distinct
  per-surface footstep samples, per-region BGM variants, chimney/house props
  for smoke sources.

## Landscape battle visual reconstruction (2026-12-13)

- Original checkout `godot-engine` at `081b157`. Pre-change recovery checkpoint (tracked binary diff and dirty files) is in `.godot/battle-landscape-20261213-084732/`. This sprint continues Hermes M3.11 without modifying combat rules, saves, or production feature defaults.
- Background inspection: Vol.5 candidate metadata and visual contact sheets show extracted strips, repeated foreground objects, and hard joins baked into source. Independent live offsets then move layers out of registration and can expose the Far extension. V2 now fits a shared aspect-preserving cover rect, with no relative drift. Kampung/Danau retain their composed Vol.5 scenes, Hutan/Gua use coherent original biome plates already in the repository, and Default keeps the existing biome selection. Filters are per background; sprites retain their existing sampling.
- Danau uses an authored alpha matte at the defective upper tree joins, retaining the original distant trees, dock and dry ground. Background and regional haze stay behind actors. Arena-only camera translations are clamped to zoom overscan; the HUD is independent.
- The five `resources/battle/profiles/` profiles use idle alpha bounds measured from the approved sheets. The party is spaced across the left on shallow depth offsets, and the foe is around 71–73% of the frame. Contact shadows, target marker, active step, lunge and recoil follow the existing arena anchors.
- The translucent command deck sits above the party, and the skill picker stays within the left lane while retaining the scrollable description/preview and fixed Back/Use footer. Enemy name, HP, Break, and selection remain separate from the actor silhouette. Camera, motion and feedback use the session reduced-motion preference.
- `BattleEquipmentVisual` adds character-authored front/back attachments in `ActorSlot.tscn`. The overlay follows the same SpriteFrames frame, alignment, scale and facing. Bind `Canonical Visual` independently from stat item IDs in `Equipment Visuals`. No equipment artwork was approved or attached. One-shot animations now return to idle correctly, and repeated idle assignments preserve frame progress.
- Focused native `BattleV2Smoke` at 1280×720 with 150% text passed with zero failures, including real pointer selection, silhouette clearance, coverage while targeting, timing, victory/defeat and repeated encounters. Regional captures span 1280×720, 1366×768, 1920×1080 and 960×540 under `.godot/battle-landscape-20261213-084732/final/`. Native runs showed the known Windows certificate diagnostic. Comprehensive regression and WebAssembly QA were not run.
- Artwork: `Vector_Valley_Battle_Background_Artwork_Request.zip` includes the Kampung/Danau replacement brief, current assets, metadata and runtime references. Kampung and Danau retain some painted repetitions. Use the existing equipment request and outstanding Vol.4A Vektor attack, Lina attack, Bram defeat, and Sari cast specifications. M6 remains postponed.
- Next for Hermes: set disposable `VV_QA_SAVE_ROOT` and `APPDATA`, run `godot --path . --resolution 1280x720 res://tests/ui/BattleV2Smoke.tscn -- --large-text`, then verify all primary landscape sizes and 100/125/150% text in native and a fresh Web QA build. Check battle transitions, pointer targeting through camera motion, and approved attachment integration once artwork arrives. Portrait refinement remains deferred.

## M3.11 Landscape-only policy and battlefield composition reconstruction (Hermes, 2026-12-13)

### Direction

- The user decided Vector Valley now targets **landscape gameplay only**.
  1280x720 is the design resolution; 1920x1080 and 1366x768 are mandatory
  targets; 960x540 and mobile landscape are secondary. Desktop and landscape
  WebAssembly are primary. Portrait (390x844) is deferred, kept working where
  practical, and removed from release gates. M6 remains postponed.
- A user gameplay screenshot showed Pengawas floating over the village
  buildings, a long diagonal party scatter, inconsistent character scale, and
  a large empty gap between groups. The screenshot file was not available in
  this session; the same defects were reproduced from the current runtime
  capture and the description, then corrected.

### Checkpoint

- Non-destructive checkpoint before edits: `../work-landscape-backup/`
  (`tracked.patch`, `untracked-code.tar`, `stash-commit.txt`,
  `git-status.txt`). Stash commit `fb368d10c5716e25cce182388bb02df28b1a6022`
  is kept under `refs/checkpoints/landscape_before`. HEAD stayed `081b157`;
  nothing was committed or pushed.

### Implemented

- **Ground-plane architecture (P0).** New `BattlefieldProfile` Resource
  (`scripts/battle/battlefield_profile.gd`) with per-background
  `ground_horizon`, `ground_depth` (back/front feet lines), `party_anchor` +
  per-ally offsets, `party_scales`, `enemy_anchor`, `hero_height`,
  `boss_height`, `regular_enemy_height`, `enemy_width_ratio`,
  `actor_safe_rect`, `camera_pivot` and `active_step`. Four editable
  `.tres` profiles live in `resources/battle/profiles/` and are assigned on
  the Arena node in `BattleScene.tscn`. The ground fractions were measured
  against the actual composed artwork (keep-aspect-covered at 16:9) for
  Kampung, Hutan, Danau and Gua.
- **Hard grounding (P0).** `BattleArena` clamps every actor's feet into the
  profile's ground depth band and HUD-safe rect, so no tuning mistake can put
  an actor on sky, roofs, water, vegetation or foreground props. The narrow
  (<520 px) portrait path keeps the legacy composition; landscape uses the
  profile.
- **Party formation (P0).** Compact staggered 2x2 cluster on the LEFT with a
  ~50 px depth spread (was a ~150 px staircase across the whole left side).
  All four characters are visible; scale range is 0.86-1.04 (was 0.74-1.08).
  The active ally steps toward the foe and returns on the next turn.
- **Enemy placement and scale (P0).** Pengawas stands on the same ground line
  as the party at 0.39 of arena height (about 281 px at 720), still clearly a
  boss; regular enemies use 0.24. Width is budgeted so a boss cannot swallow
  the interface. The foe stays on the RIGHT; the party faces right and the foe
  faces left.
- **Shadows and motion (P1).** Contact shadows were tightened and enlarged
  (soft stacked falloff, no opaque disc). `hero_shadow_point()` and
  `enemy_shadow_point()` include the attack lunge, recoil and the authored
  animation's horizontal offset, and the active ring follows the actor, so
  nothing detaches during attack/recovery. Vertical idle bob is deliberately
  excluded from the shadow so it stays on the ground.
- **Battle interface (P1).** Composition exports moved out of
  `BattleInterfaceV2` into the profiles; the interface keeps styling and HUD
  geometry. The timing band is now a slim bottom-centre strip (y 620-704)
  below every actor's feet. Camera pivot comes from the profile. The enemy
  target diamond is larger, ivory with a dark outline, and sits above the
  boss's head without covering face, silhouette or equipment.
- **Landscape policy (P1).** `project.godot` handheld orientation is now
  landscape (0). New `scenes/boot/OrientationNotice.tscn` +
  `scripts/boot/orientation_notice.gd` show a lightweight, non-blocking
  rotate-to-landscape hint in portrait on web/mobile (or with
  `VV_FORCE_ORIENTATION_NOTICE=1`); it never pauses the tree, changes
  gameplay state, touches saves or blocks input. AGENTS.md, PROJECT_STATUS.md
  and this handoff record the policy.

### Focused validation

- `res://tests/ui/BattleV2Smoke.tscn`: **0 failures at 1280x720** and
  **0 failures at 390x844 with --large-text** (deferred portrait preserved).
  New assertions cover profile resolution, all four ally feet and the foe
  feet inside the ground band, party left of the foe, and separate formation
  slots.
- Runtime captures reviewed with vision at 1280x720, exact 1920x1080,
  1366x768 and 1280x720 at 150% text, for Kampung (Pengawas and Lumut Liar),
  Hutan, Danau and Gua. Reviewed states: command, skill picker, target,
  boost and attack (lunge with attached shadow and boss recoil).
- The 150% text capture shows no clipping, no UI overlap and all commands
  reachable. The timing panel covers no actor.
- Full regression suites were not repeated in this pass (out of scope, per
  the direction). Portrait tests were not weakened or deleted.

### Evidence

- `Vector_Valley_Landscape_Battle_Review.zip` (before/after captures, all
  regions, 1920x1080, 150% text, attack presentation, smoke captures and the
  orientation notice).

### Exact next action

- Review the landscape captures with the Development Lead. If accepted,
  authorize the Git checkpoint. Equipment overlay integration waits for the
  artwork team's response to `Vector_Valley_Equipment_Artwork_Request.zip`;
  no placeholder equipment was created.

## M3.10 Final battle composition (Hermes, 2026-12-13)

### Implemented

- **Original orientation restored (P0).** Party on the left, foe on the right.
  Canonical battle art was inspected cell by cell: the four hero cells are
  drawn facing 3/4 RIGHT and the Pengawas cell faces LEFT (symmetric foes are
  front-on). The production composition therefore needs no mirror; optional
  `party_flip_h` / `enemy_flip_h` presentation hooks exist for alternate art
  and default to false. Attack lunges (+x for the party), enemy recoil (+x,
  away from the party) and the camera's target emphasis now match the art.
- **Full-screen battlefield (P0).** The V2 interface is mounted at the
  BattleScene root instead of inside the legacy `Margin` container, so
  `ArenaSlot`, `BattleBackground` and the GroundFx are 1280x720 (verified at
  runtime: Arena=(1280,720), Layered=(1280,720)). The village art now fills the
  frame behind the HUD and command deck.
- **Independent safe regions.** `BattleArena` gained `party_bounds` and
  `enemy_bounds`. The party may stand lower on the left (the command deck
  never reaches it), while the foe stays above the bottom-right deck. Actor
  height and formation mapping use these regions, so the background can be
  full-bleed without actors standing behind panels.
- **Formation.** Staggered 2x2 diagonal preserved, now leading with the front
  pair toward the foe: Vektor (0.22, 0.90), Lina back (0.06, 0.72), Bram front
  (0.32, 0.97), Sari back (0.15, 0.78), scale 0.74-1.08. Depth sorting by
  ground contact and the active step (+x, toward the foe) are unchanged.
- **Shadows (P0).** The single opaque disc was replaced by four stacked
  translucent ellipses (wide penumbra to small core), with actor-specific
  radii from height (party 0.38, foe 0.44), 0.22 squash and a 4 px forward
  offset. The BattleGroundFx layer and its corrected order above the
  background are preserved.
- **Command, timing and message regions (P0/P1).** The vertical command deck
  stays bottom-right and widens left for the skill picker. The timing panel
  moved to the bottom-centre band (520-980) where it covers neither party nor
  foe; the action message runs along the bottom-left. Framing does not change
  between command, skill, timing and result states.
- **Enemy information and targeting (P1).** The foe panel stays on the left,
  clear of Pengawas. The target marker is now a 26 px diamond with an outline
  and no dark backing plate, positioned above the foe's head.
- **Turn order (P1).** Compact 18 px portraits, transparent chip backgrounds,
  gold double-border on the current turn, a thin connecting rail and the
  existing authoritative order.

### Focused validation

- `res://tests/ui/BattleV2Smoke.tscn`: **0 failures** at 1280x720 and at
  390x844 with `--large-text`. Compact keeps one-row commands, a scrollable
  skill region, the fixed footer and the 2-column party strip.
- Runtime captures reviewed with vision: full-screen coverage, party-left /
  foe-right, mutual facing, staggered spacing, soft shadows, HUD clear of the
  boss, and the timing panel not covering actors.
- Multiple-enemy encounters remain unsupported (the engine runs one enemy).
- Web export was not re-run in this pass; all changes are GDScript/scene-only.

### Artwork handoff

- `Vector_Valley_Equipment_Artwork_Request.zip` exports section 3.1 of
  `docs/ASSET_PRODUCTION_REQUESTS.md` plus the four battle idle sheets,
  available attack/cast sheets, the four battle SpriteFrames resources, a
  metadata summary, the canonical 4x4 atlas sheets and the four portraits.
  It states the facing-right attachment orientation and contains no
  placeholder equipment.

### Evidence

- `Vector_Valley_M3_10_Battle_Composition_Review.zip`: Pengawas command /
  skill / target / boost, normal enemy, compact 390x844 at 150% text, and the
  BattleV2Smoke captures at both sizes.
- Non-destructive checkpoint before this pass: `../work-m3_9-backup/`
  (the tree was already checkpointed before M3.9; no reset was performed).

### Exact next action

- Review the M3.10 captures with the Development Lead. If accepted, authorize
  the Git checkpoint and send the equipment request ZIP to the artwork team;
  then integrate the eight overlays when they arrive.

## M3.9 Octopath-inspired battle presentation (Hermes, 2026-12-13)

### Checkpoint

- Non-destructive recovery checkpoint before edits:
  `../work-m3_9-backup/` (`tracked.patch`, `untracked.tar`,
  `stash-commit.txt`, `git-status.txt`). Stash commit
  `70483730333202083e3f371c387e888e1bc12273` is also kept under
  `refs/checkpoints/m3_9`. HEAD stayed `081b157`; nothing was committed.

### Implemented composition

- **Battlefield (P0).** Battle V2 now composes enemies on the left and the
  party on the right with a deliberate dueling lane between them. The party is
  a staggered 2x2 diagonal (normalized slots 0.595-0.835 x, 0.745-0.965 y) with
  per-slot perspective scale 0.76-1.08. The active ally steps toward the foe
  (`active_step`, normalized) and ordinary idle positions stay fixed.
- **Depth and grounding (P0).** Hero draw order is now sorted by actual ground
  contact instead of a hardcoded slot order; farther slots receive a cooler,
  dimmer tint. Contact shadows, the active-ally ring and the pointer are drawn
  by a new `BattleGroundFx` layer between the authored background and the actor
  sprites. Before this, the layered `BattleBackground` child covered everything
  the arena drew in its own `_draw` (shadows, ring, atmosphere) - a real
  layering bug, not just weak alpha.
- **Scale (P0).** `BattleArena.integer_scale_snap` is disabled for V2, so actor
  height is continuous instead of jumping 56 -> 112 -> 168. V2 uses
  `hero_height_tall` 0.33 and `enemy_height_ratio` 0.64: the boss stays much
  larger than a party member without dwarfing the formation.
- **Atmosphere (P2).** Restrained vertex-colour grading (ground haze, edge
  vignette, faint warm sky kiss) in the ground layer. No blur touches sprites
  or the interface.

### Interface changes

- **Turn order** moved to the top-left (Octopath grammar), portrait chips
  20x20, a connector rail, a titled header plate and a stronger current-turn
  frame. The foe chip shows its first name word; the full name stays in the
  tooltip and the foe panel.
- **Party status** is a compact vertical column in the upper-right on desktop
  (one column, authoritative AP/BP/Boost line, HP bars, active/KO/guard state
  and the equipped-gear name). Compact keeps the two-column bottom strip.
- **Command menu** is a narrow vertical panel bottom-right (268 px; widens to
  470 px when the skill picker opens instead of growing over the party). Boost
  controls sit in the header above the command list, commands use a gold
  left-edge focus cursor, and the skill list adds a selection cursor, remaining
  AP, disabled-state colour and a fixed Back/Use footer.
- **Foe information** sits under the turn order on the left, closer to the
  enemy: name, numeric HP + bar, discovered weakness line and a compact
  `BREAK n/3` badge (gold `BREAK!` while broken).
- Compact (390x844, 150% text) keeps one-row commands, a scrollable skill
  region and the fixed footer; it does not try to mirror the desktop layout.

### Equipment findings

- Equipment is **stat-only**: `equipment:0` none, `equipment:1` Lencana Daya
  (+4 ATK), `equipment:2` Jubah Pelindung (+4 DEF). There is no attachment or
  visual-equipment system.
- Battle idle uses `resources/characters/party_<name>_battle_frames.tres`
  (128x128 cells, feet (64,120)); these frames contain no weapons or
  accessories. Exploration uses separate `pack_<name>_frames.tres` and those
  frames are never reused in battle.
- No canonical equipment artwork exists, so no placeholder was attached. The
  status panel now shows the authoritative equipment name from
  `BattleState.data.equipment`.
- Eight overlay requests (`eq_<char>_badge`, `eq_<char>_cloak`) with frame
  size, frame counts, facing, anchor and target resources are in
  `docs/ASSET_PRODUCTION_REQUESTS.md` section 3.1.

### Focused validation

- `res://tests/ui/BattleV2Smoke.tscn`: **0 failures** at 1280x720 and at
  390x844 with `--large-text`.
- Combat 154/0; Modern Battle 39/0. No combat rules, timing, rewards, AI, turn
  calculation or save schema were touched.
- `tests/benchmark/BattleV2Capture.tscn` captured the mandatory Pengawas
  encounter (kind 3), a normal enemy (kind 0) and compact frames: command,
  skill picker, target and boosted states.
- Multiple-enemy encounters are not supported: the current combat engine runs
  one enemy per battle, so no multi-enemy panel layout was invented.

### Remaining defects

- Skill detail and the preview card can still scroll below the first visible
  skill rows at compact size; the footer stays fixed.
- Party facing is the canonical front/three-quarter art - no new art was
  generated, so no directional flip was applied.
- The enemy target reticle was restyled (teal-bordered badge, white diamond)
  after a visual review found it blending into the boss's gold ornamentation.
- Web QA export succeeded and booted in Chromium with zero JavaScript errors
  (canvas present, title screen reached). A full browser battle lane was not
  re-run in this pass.
- M6 audio remains postponed.

### Evidence

- `Vector_Valley_M3_9_Battle_Presentation_Review.zip` at the repo root:
  Pengawas and normal-enemy command/skill/target/boost captures, compact
  captures, and the Battle V2 smoke captures at both sizes.

### Exact next action

- Review the captures in the archive with the Development Lead, then (if
  approved) authorize the Git checkpoint and ask ChatGPT for the eight
  equipment overlay sheets in section 3.1.

## M4/M5 final refinement (Hermes, 2026-12-13)

### Implemented

- **WebAssembly glyphs (P0).** `scripts/ui/hud_glyph.gd` draws the touch d-pad
  arrows and the region-banner diamond with primitives; the bundled Web fonts
  have no ▲ ◀ ▼ ▶ ◆ and rendered .notdef boxes. Touch actions, hit areas,
  accessibility names, keyboard input and the Compatibility renderer are
  unchanged. Verified in a fresh Web QA capture: solid arrows on all four
  buttons and a drawn diamond ornament.
- **Compact region reveal.** `region_entrance_v2.gd` now uses a 170 px name
  pill with a 17 px font, no ornament and a compact panel style; the desktop
  card is unchanged. Reduced motion still shows/hides without a tween.
- **Minimap readability.** Higher-contrast terrain palette, dark halos under
  exits/NPCs/objective, a larger outlined player arrow, and whole-pixel
  terrain scaling: integer scale only when >= 1 px per tile, otherwise the
  exact fit scale (a 160x160-tile region needs 0.625 in a 168x100 panel, and
  forcing integer had pushed the player marker outside the panel). Linear
  filtering only when downscaling. The static terrain cache and separate
  marker redraw are preserved.
- **Diagram labels.** Labels are queued while arrows draw, placed after all
  arrows, and scored against other labels, the axis captions and the arrow
  shafts. B/C no longer collide in the forest diagram.
- **Puzzle feedback visibility.** `vector_puzzle.gd` scrolls the feedback
  line into view after submitting or toggling a current.
- **Settled shop capture.** The shop screenshot is taken 0.45 s after the page
  switch; the earlier dim look was the unfinished transition, not a defect.

### Focused verification

- Native `ExplorationV2Smoke`, now also covering: all three puzzles solved
  through the panel (wrong answer keeps feedback), forest sign activation,
  a real tonic purchase through the Inventory Buy button (scrolled into view
  first), region reveal under reduced motion, and a real pointer press on the
  compact touch d-pad (move_up pressed and released).
  **0 failures at 1280x720, 390x844 with 150% text, and headless.**
- Web QA `explore` lane: 8/8 in Edge 159 (Swiftshader): HUD + minimap, real
  keyboard movement, region transition, NPC dialogue, puzzle modal, menu
  ownership, compact resize, Battle V2 mount.
- PerfRunner: 162 passed, 0 failed (world load 420 ms, ready 662 ms).
- Headless exit holds only AudioService playback state.

### Proposed Git checkpoint (NOT staged)

Classification of the 106 working-tree entries:

- Production implementation (include): `autoload/app.gd`,
  `core/combat/battle_state.gd`, `core/rpg/party_state.gd`,
  `resources/ui/vector_flow_v2_theme.tres`, `resources/ui/vf_v2_detail_panel.tres`,
  `scenes/battle/v2/`, `scenes/ui/v2/`, `scenes/world/WorldPhase9.tscn`,
  `scenes/world/v2/`, `scripts/battle/battle_arena.gd`,
  `scripts/battle/battle_scene.gd`, `scripts/battle/v2/`, `scripts/boot/main.gd`,
  `scripts/ui/hud_glyph.gd`, `scripts/ui/vector_diagram.gd`,
  `scripts/ui/vector_puzzle.gd`, `scripts/ui/vf_menu.gd`,
  `scripts/ui/vf_pages_system.gd`, `scripts/ui/vf_theme.gd`, `scripts/ui/v2/`,
  `scripts/world/exploration_camera_v2.gd`, `scripts/world/region_layout.gd`,
  `scripts/world/world_controller.gd`, `scripts/world/world_proof.gd`,
  `scripts/world/world_view.gd`, `scripts/world/v2/` (+ each script's `.uid`).
- Automated tests (include): `tests/ui/BattleV2Smoke.tscn`,
  `run_battle_v2_smoke.gd`, `ExplorationV2Smoke.tscn`,
  `run_exploration_v2_smoke.gd`, `V2ReadinessRunner.tscn`,
  `run_v2_readiness.gd`, `tests/benchmark/run_v2_capture.gd`,
  `tests/perf/ProfileWorldLoad.tscn`, `profile_world_load.gd`.
- Developer tools (include): `tools/v2_browser_qa.mjs`.
- Documentation (include): `AGENTS.md`, `PROJECT_STATUS.md`,
  `docs/DEVELOPMENT_HANDOFF.md`, `docs/V2_PARITY_CHECKLIST.md`,
  `docs/AGENT_HANDOFF.md`.
- Generated evidence (EXCLUDE): every root `*.zip` archive (27 files,
  including this milestone's `Vector_Valley_M5_Exploration_Review.zip`) and
  `.godot/` (gitignored).
- Engine-generated configuration (decide): `project.godot` - the 4.8 editor
  re-serialized the input map and bumped `config/features` 4.7 → 4.8. Include
  only if the Godot 4.8 upgrade ships with this commit; otherwise restore the
  old file.
- Unrelated user changes: none found (AGENTS.md is project documentation).

### Remaining technical debt / next actions

- Manual F5 playthrough still needed for actual portal traversal, quest and
  discovery marker updates, 100/125% text and multitouch gestures.
- The deterministic `battle:auto` policy stalls at the command menu in the
  browser encounter; the battle-return stays covered by the battle lane.
- NPC portraits are missing for most NPCs (only Kakek Vektor and the party
  have portraits) - artwork request for ChatGPT.
- M6 Game Feel & Audio remains postponed by the user; nothing in it was
  started.

## M4/M5 verification and refinement (Hermes, 2026-12-13)

- **Reproduced Codex's checkpoint.** Native `ExplorationV2Smoke` passed as
  reported at 1280x720 and 390x844/150%. Code, HUD, minimap, dialogue,
  puzzle and camera implementations were inspected, not rebuilt.
- **Minimap review:** terrain is rebuilt only on map change; markers are
  redrawn separately from hashed visited/talked state; exits appear only for
  visited destinations, NPCs only after conversation, the tracked objective
  only in its own region. Player mapping uses `player_center()` over the same
  aspect-centred scale as the terrain TextureRect, so the marker matches the
  drawn map. No separate authoritative world state was added.
- **Camera review:** exponential follow with look-ahead, map-bound clamping,
  pixel-snapped Camera2D position, snap on region/view change and teleport,
  reduced-motion immediate mode. Movement speed, collision and portals are
  untouched.
- **Extended the focused smoke (no assertions weakened):**
  `tests/ui/run_exploration_v2_smoke.gd` now captures the region reveal,
  drives all three puzzles through the puzzle panel's own submit path
  (wrong answer keeps the panel open with feedback, correct answer solves),
  reads the forest sign to activate the current puzzle, checks the merchant
  context reaches the Inventory page, and captures each state. Results:
  0 failures at 1280x720, 390x844/150% and headless.
- **Web QA:** fresh export from this tree, new `explore` lane in
  `tools/v2_browser_qa.mjs` (run with `?explore2=1`). 8/8 checks in Edge 158:
  HUD V2 + sized minimap, real keyboard movement, region transition updating
  HUD and minimap, NPC dialogue open/close with real keys, puzzle modal
  open/close with real keys, menu ownership, compact resize, Battle V2 mount
  from exploration. QA-only additions: `__vvState` fields
  (`exploration_v2`, `puzzle_open`, `menu_open`) and `window.__vvMenu` /
  `window.__vvPuzzle` flags, because the world pauses while a modal is open.
- **Performance/lifecycle:** PerfRunner 162 passed, 0 failed (world load
  420 ms vs 500 ms, ready 662 ms vs 1 s, battle load 213 ms). Headless exit
  diagnostics show only AudioService playback state (2 WAV streams, 2
  playbacks, field BGM/ambience) - the known audio remainder, no exploration
  UI or node leaks.
- **Evidence:** `Vector_Valley_M5_Exploration_Review.zip` (native desktop and
  compact sequences, browser captures, browser report).
- **Remaining for QA:** manual F5 playthrough of portal traversal, quest and
  discovery marker updates, 100/125% text, reduced motion, touch gestures and
  a browser shop purchase. The deterministic `battle:auto` policy stalls at
  the command menu in this encounter, so the browser battle-return is covered
  by the existing battle lane instead. The region banner is transient but
  covers the middle of the compact battlefield while shown.
- No commit or push was made.

## M4/M5 exploration checkpoint (2026-12-13)

- Original checkout on `godot-engine`, HEAD `081b157`. Pre-M4/M5 status, binary diff and copies of dirty files are in `.godot/m45-20261213-031217/`. Prior Hermes battle composition and cinematic updates are the baseline.
- A normal editor F5 start enables Menu, Battle and Exploration V2 through `scripts/boot/main.gd`. Windowed boot confirmed the three-interface ON line in `.godot/m45-20261213-031217/boot/preview.log`. `VV_LEGACY=1` or `-- --legacy` selects the original interfaces. All three flags default to false in exported builds. In Web QA, `?explore2=1` enables exploration independently.
- The world root mounts the HUD, dialogue, region title and compact touch deck through scene resources. Puzzles still use the existing modal pause and controller contracts. `WorldController.interaction_context()` reads the same nearest object and puzzle range as field input. Automatic portals remain automatic.
- `ExplorationHudV2` reads region, active objective, and side quest progress directly from the controller. `ExplorationMinimapV2` caches WorldDefs/RegionLayout geometry and redraws moving markers separately. Exits are shown when their destination is visited, NPCs after conversation, and the tracked quest marker in its own region. The minimap can collapse. Narrow HUD shows the target and location, with full detail in Journal.
- Dialogue V2 binds controller dialogue signals, uses existing portraits where available, and advances the same pages by keyboard or pointer. Merchant dialogue reads tonic price from inventory and directs the player to existing Inventory purchases. The three puzzle modes keep the same rules and show actual problem vectors and the player's selection/input. Compact puzzle opens at the diagram with scrollable fields and fixed actions. Modal touch controls are hidden while the authored dialogue or puzzle owns interaction.
- The exploration camera adds pixel-snapped follow and directional look-ahead with immediate clamped reframe on region entry, viewport change, or reduced motion. Region title uses actual map name. The existing game clock, collision, portals, saves, combat and puzzle rules are unchanged.
- New files: `scenes/world/v2/Exploration{Hud,Minimap,Touch}V2.tscn`, `scripts/world/v2/exploration_{hud,minimap}.gd`, `scripts/world/exploration_camera_v2.gd`, `scenes/ui/v2/{ExplorationDialogue,RegionEntranceV2,VectorPuzzleV2}.tscn`, `scripts/ui/v2/{exploration_dialogue,region_entrance_v2}.gd`, and `tests/ui/ExplorationV2Smoke.tscn` with `run_exploration_v2_smoke.gd`. Modified: `autoload/app.gd`, `scripts/boot/main.gd`, `WorldPhase9.tscn`, world view/controller/proof, `scripts/ui/vector_puzzle.gd`, V2 menu/settings scripts, and the status/handoff documents.
- Focused native `ExplorationV2Smoke`: zero failures at 1280×720 and 390×844 with 150% text. Covered legacy fallback, opt-in HUD, region change, merchant prompt/dialogue, puzzle pause/return, menu pause/return, and retained scale. Six representative captures and logs are in `.godot/m45-20261213-031217/final/`. Camera and individual dialogue/puzzle smokes also passed. Native certificate diagnostic remains. Headless exit reported 2 ObjectDB instances and 1 resource in the focused HUD run.
- Known limits: at 150% text, the narrow tracker shows the target and location, with full text in Journal. Compact puzzles require vertical scrolling. Native smoke exercised puzzle open/close and dialogue progression, while full solve/failure/report paths, mobile keyboard, touch gestures, and actual portal traversal remain for QA. The headless shutdown diagnostic is unclassified. Ambient and movement polish are deferred. M6 has not started.
- No M4/M5 artwork is outstanding. Existing Vol.4A requests remain Vektor attack, Lina attack, Bram defeat, and Sari cast.

### Hermes reproduction and next actions

From the repository root in PowerShell:

```powershell
$godot = 'D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe'
$qa = (Join-Path (Get-Location) ('.godot/qa-m45-' + [guid]::NewGuid())).Replace('\', '/')
foreach ($resolution in @('1280x720', '390x844')) {
    $run = "$qa/$resolution"
    $env:VV_QA_SAVE_ROOT = "$run/saves"
    $env:APPDATA = "$run/appdata"
    New-Item -ItemType Directory -Force $env:VV_QA_SAVE_ROOT, $env:APPDATA | Out-Null
    $options = @("--shot-dir=$run/shots")
    if ($resolution -eq '390x844') { $options += '--large-text' }
    & $godot --path . --resolution $resolution --log-file "$run/runtime.log" res://tests/ui/ExplorationV2Smoke.tscn -- @options
}
```

Existing evidence is in `.godot/m45-20261213-031217/final/{1280x720,390x844}/`. Each folder has `runtime.log`, `error.log`, and `shots/{hud-region-shop,dialogue,puzzle}.png`.

1. Reproduce both runs. Then use normal F5 and the legacy override to test real controls, portal and map boundaries, quest updates and discovery markers, minimap collapse, merchant interaction, all three puzzle outcomes, 100/125/150% text, reduced motion, and returns from menu and battle.
2. Run World, Region Layout and relevant terrain regressions, Main/Full playthroughs, and a lifecycle/performance check. Compare shutdown diagnostics against the same legacy scenario.
3. Export fresh Web QA. Verify legacy with no flags, exploration with `?explore2=1`, and shared menu interactions with `?explore2=1&vf2=1`. Exercise battle separately through the existing QA opt-in and verify the flags remain off in Web Release. Check desktop and mobile layouts, pointer/touch and soft keyboard, and camera frame pacing before recommending activation.

## M3.8 battle composition + cinematic presentation (Hermes, 2026-12-12)

### Composition (user playtest feedback), verified with runtime captures

- Command deck is content-sized at every width (desktop 424x123 at y=469
  instead of a fixed 200 px band) and stays in the left column.
- Wide stages shift the party formation right by `wide_formation_offset`
  (0.28 of the arena) so the command column owns the left side.
  `_ally_marker` stays the single source for feet positions, so target
  markers, active ring and popups follow.
- Compact stacking: turn order strip at the very top, enemy panel below it,
  arena ends where the fixed deck begins, deck compacted (actor line hidden,
  hint one line) so the battlefield band grows from ~65 px to ~115 px. All
  four party sprites and the enemy are visible above the deck; the message
  line hides during MENU at compact (it sat on the party).
- Enemy panel is contextual (360 px wide on desktop, was the full 1204) and
  height-fitted; numeric `HP n/m` unchanged.
- Turn order moved out of the bottom strip into `BattleTurnOrderV2`
  (top-right on desktop, top strip on compact). Bottom strip keeps the party
  cards (`BattleStatusV2`, now 104 px tall on desktop).
- Grounding: two-tone contact shadow (penumbra + core, 1 px down),
  perspective formation scales, attack lunge and enemy recoil driven by the
  existing decay timers. No BattleState access.

### Cinematic presentation (`battle_interface_v2.gd`)

- Entrance reveal: 0.2 s HUD fade + arena settle from 1.03 to 1.0.
- Camera: transforms the arena slot only (target markers are inside it, so
  pointer/target mapping stays consistent). Phase framing (menu/player
  prep/enemy windup/result), target emphasis on skill preview, 1.045 overscan
  punch + shake on enemy HP loss, settle on victory/defeat.
- Timing verdict tint on the timing region; the prompt text stays
  authoritative.
- UI cues on picker open/close/confirm through AudioService.
- All motion is skipped under `VfMotion.prefers_reduced_motion()`.

### Browser verification (fresh Web QA export, Edge 158)

- Root cause of the old battle pointer failure was in the harness:
  `clickBattle` treated the battle snapshot's `[left, top, right, bottom]`
  as `[x, y, w, h]`, so the tap landed outside the canvas. Fixed; the battle
  lane now opens the skill picker with a real pointer tap at 1280x720 and at
  390x844, and keeps keyboard for skill/target/confirm/cancel/timing/victory.
- Battle lane: all waits passed; the known teardown message ("Render process
  gone") appears after the report is written and Edge exits 0.
- Review package: `Vector_Valley_M3_8_Cinematic_Review.zip` (native desktop
  and compact sequences, browser battle captures, browser-report.json).

### Validation

- `res://tests/ui/BattleV2Smoke.tscn`: 0 failures at 1280x720, 390x844 with
  `--large-text`, and headless.
- No combat rules, timing windows, rewards, save schema or authoritative
  state were touched; no canonical artwork was replaced.

### Remaining / next

- Skill row labels still ellipsize in the narrow picker (detail line and
  tooltip carry the full text).
- Victory/defeat transition is still the existing card fade plus camera
  settle; a dedicated reward beat and a transition back to exploration are
  open.
- Missing audio assets for a future Game Feel milestone: distinct select /
  confirm / cancel cues, impact variants, victory sting (only `ui_click`,
  `battle_hit` and `crystal_chime` are approved today).
- No commit or push was made.

## M3.7 compact battle structure (Hermes, 2026-12-12)

- **Real compact geometry:** at 390x844 with 150% text `content_scale_factor`
  is 4.923, so the logical viewport is 260x563 and the battle interface is only
  216 px wide. Every fixed offset (enemy panel right = 376, console right = 440)
  overflowed it. The handoff numbers from M3.6 (console at y=344) were the
  100% layout, not the 150% one.
- **Pointer root cause, corrected:** `Viewport.push_input()` expects window
  coordinates unless `in_local_coords` is true. The old smoke fed
  `get_global_rect()` canvas coordinates straight in, so at 150% it hovered a
  different point than the button. With viewport-local input the Skills button
  is hovered and clicked on the pre-change tree. The smoke now pushes events in
  viewport space (documented in the test); the assertion is unchanged and
  stronger in the new layout.
- **Structural reconstruction (`BattleInterfaceV2.tscn`,
  `BattleCommandsV2.tscn`):** the `ConsoleScroll`/`Console` scroll wrapper is
  gone. A fixed `ConsoleDeck` holds the commands component directly. Inside
  `BattleCommandsV2`, the command row, boost stepper and hint are fixed; skill
  rows, skill detail and the damage preview live in `SkillScroll` (the only
  scrolling region); Back/Use are a fixed footer below it. The preview is
  reparented into the skill scroll at ready, so it no longer competes with the
  commands for space.
- **Deck sizing (`battle_interface_v2.gd`):** desktop keeps the previous
  424x200 deck at (38,344) with the command row at y=377. Compact sizes the
  fixed deck from the content minimum, capped by the space between the enemy
  panel (+ message line) and the status strip; when the picker is open the
  scroll region gets up to ~45% of the interface height. `picker_changed`
  from the commands component drives the resize.
- **Enemy panel:** anchored to both sides (16/-16) and height-fitted to its
  wrapped content; the HP label keeps its numeric `HP n/m` text with no wrap.
- Verified with `res://tests/ui/BattleV2Smoke.tscn`: **390x844 `--large-text`
  0 failures**, **1280x720 0 failures**, **headless 0 failures** (the headless
  display server's 64x64 dummy window is normalized to 1280x720 first). New
  assertions cover enemy fit + numeric HP, all three primary commands inside
  the fixed deck, the skill region actually scrolling, and Back/Use staying in
  the deck while scrolled. Desktop visuals were re-reviewed; compact command
  and skill-picker captures were reviewed at 390x844/150%.
- Not run (out of scope for this pass): full regression suites, browser QA,
  camera/transitions. Skill row labels still ellipsize at 184 px width (the
  detail line below carries the full text).

## M3.6 battle UI component reconstruction (Hermes, 2026-12-12)

- **Compact pointer root cause (measured):** at 390x844 with 150% text the
  command buttons report global rects around y=112 (Quick 48, Skills 112,
  Guard 145) while the ConsoleScroll viewport starts near y=344. The buttons
  are outside the visible scroll viewport, so `get_global_rect()` is an
  unclipped rectangle and the hovered control at that point is the Commands
  panel. The control is genuinely inaccessible by pointer at that moment -
  the assertion is correct, not stale.
- **Desktop command width:** the console is now 440 px at desktop (was 640) so
  the command panel no longer spans half the battlefield; the panel still
  fills the console horizontally. Narrowing the Commands instance itself
  (`size_flags_horizontal = 0`) broke the skill-target flow in the smoke and
  was reverted with that regression recorded.
- Verified: BattleV2Smoke 1280x720 -> 0 failures, pointer hover/click on
  Skills works. 390x844/150% -> keyboard flow passes, pointer check fails as
  measured above.
- Still open: dedicated compact composition that keeps the command controls
  inside the scroll viewport, skill footer, active timing capture, browser
  pointer re-verification, camera/transitions.

## M3.5 dedicated battle layout completion (Hermes, 2026-12-12)

- **Tangkis visibility root cause:** the three command buttons still carried
  `size_flags_horizontal = 3` from the VBox experiment, so each expanded to
  ~600 px and Tangkis was pushed off-screen (measured rects: Guard at x=1266,
  width 620). With shrink flags restored: Serang 68 px at x=48, Skill 48 px at
  121, Tangkis 74 px at 174 - all visible, and native pointer hover/click lands
  on them ("hovered at Skills center: Skills").
- Quick label shortened to "Serang"; hint to "Serang langsung, pulihkan 1 AP.".
- Checkpoint for the sprint: `../work-m3_4-backup/` (stash `043f294`).
- **Still open:** compact 390x844 at 150% native pointer check fails (Skills
  button centre outside the console scroll viewport, hovered control is the
  status strip); vertical command menu renders empty rows; browser pointer
  needs a fresh export; active timing-window capture and camera/transitions
  not produced.
- Review archive: `Vector_Valley_M3_5_Final_Review.zip`.

## M3.4 battle layout and interaction recovery (Hermes, 2026-12-12)

- Checkpoint: `../work-m3_4-backup/` (stash `043f294`, tracked.patch, untracked.tar).
- **Pointer root cause (confirmed, game-side, not harness):** the empty
  `TimingSlot` VBoxContainer overlays the console region and defaulted to
  `mouse_filter = STOP`, swallowing every click there. Native probe:
  `gui_get_hovered_control()` returned `TimingSlot` before the fix and `Skills`
  after. TimingSlot and the status strip now use `mouse_filter = 2`; real
  pointer input opens the skill picker natively.
- **Layering contract:** arena actors use z 0-4 (`battle_arena.gd`), so HUD
  bands are Enemy 10, Status 10, Message 12, Console 20, Timing 30, Result 100.
  Target markers sit at z 5 (battlefield-local). The enemy panel is no longer
  drawn under the arena.
- Arena bottom margin (-148 px) keeps actors above the status strip.
- Timing interface shares the console region (console hides during timing).
- **Unresolved:** vertical command menu still renders empty rows (tried VBox +
  shrink flags + explicit font colors); reverted to the horizontal compact row.
  Compact 390x844 at 150% still fails the native pointer check because the
  Skills button center is outside the console scroll viewport (hovered control
  is the status strip); keyboard path passes. Browser pointer re-verification
  needs a fresh export. Camera/transitions not implemented.
- Review archive: `Vector_Valley_M3_4_Recovery_Review.zip`.

## M3.3 battlefield-first layout (Hermes, 2026-12-12)

- Checkpoint before edits: `../work-m3_3-backup/` (tracked.patch, untracked.tar, stash `c4282f0`).
- `BattleInterfaceV2.tscn` no longer stacks panels in a VBox. The arena slot is
  full-bleed behind the HUD, the enemy panel is a top-left overlay (z-index 5,
  it was drawn under the arena before), the command console is a bottom-left
  overlay (640 px wide, full width when narrow), and turn order + party cards
  form a bottom strip. Node names/paths are unchanged, so the scripts still
  work.
- Command buttons are compact and fit one row (Serang cepat / Skill / Tangkis).
  A vertical VBox variant was tried and reverted: its buttons rendered empty
  rows, so the known-good horizontal flow stays.
- Verified: BattleV2Smoke 0 failures at 1280x720 and at 390x844 with
  `--large-text`; repeated encounters flat (499 nodes, +0.05 MiB); enemy panel,
  command row and hint confirmed readable by screenshot review.
- Browser pointer taps on the battle console are still not delivered in the
  QA harness (focus stays on Quick after a tap on Guard/Skills); the battle
  lane stays keyboard-driven and was last verified before this relayout, so a
  fresh export is needed to re-verify it. Battle camera, transitions and the
  browser defeat case remain open.
- Review archive: `Vector_Valley_M3_3_Cinematic_Review.zip` (1280 and 390
  captures of command, skill preview, timing input, victory and defeat).

## M3.2 battle integration and technical completion (Hermes, 2026-12-12)

- Defeat presentation completed and verified in `BattleV2Smoke`: the real
  `begin_turn()` rule detects the downed party, the result shows "Regu Tumbang"
  with no reward rows, offers "Kembali ke wilayah", pays no coins, restores the
  party through the legacy respawn, and returns to the field. Repeated
  encounter entry/exit is flat (nodes 499 -> 499, memory 141.48 -> 141.64 MiB).
  Exit diagnostics after two battles are 6 ObjectDB / 3 resources (AudioService
  baseline is 4/2); no node or CanvasItem RID leaks.
- Web QA battle lane added to `tools/v2_browser_qa.mjs` (`battle` suite) with
  QA-only fixtures in `world_proof.gd` (`battleui:v2|legacy`, `encounter:<kind>`)
  and a Battle V2 QA snapshot (`__vvBattleSnapshot`, control rects, phase,
  focus). It drives real keyboard input through command selection, skill
  picker, target preview and cancellation, confirm, timing input, victory,
  legacy fallback and a compact-layout encounter. Hardware Edge (RTX 2060
  SUPER, D3D11) run: all waits passed; screenshots battle-command,
  battle-target, battle-timing, battle-victory, battle-legacy, battle-compact.
  Pointer taps on the battle console did not activate the button (menu pointer
  works), so the battle lane uses keyboard input and the snapshot only for
  assertions.
- Vector Flow UI suite re-run against the final polished implementation:
  271 checks, 0 failures.
- Review archive refreshed: `Vector_Valley_M3_Review.zip` (native 1280/390
  battle captures + defeat + browser battle captures).

## M3.1 continuation (Hermes, 2026-12-12)

Recovery checkpoint before this session's edits: `../work-m3-backup/`
(`tracked.patch`, `untracked.tar`, stash `f86eacf`). Existing user/Codex work was
preserved; nothing was reverted or recommitted.

M2.6 technical closeout (current tree, Godot 4.8 Steam, disposable saves):
- V2 readiness: 97 checks / 0 failures at 1280x720; 94 / 0 at 390x844 on a
  fresh save root. Reusing one `VV_QA_SAVE_ROOT` across readiness runs leaves a
  QA slot behind and makes "new slot saved" fail - use a fresh root per run.
- Equipment comparison gap fixed: it showed only ATK/DEF although the parity
  checklist claimed HP/ATK/DEF/SPD. `party_state.equipment_preview()` now also
  returns max HP and speed (unchanged by equipment, so the rows document that
  equipment does not alter them) and `VectorFlowGearV2.tscn` has HP/SPD rows.
- Save continuity 174/0; legacy fallback exercised in the browser lane;
  PerfRunner 155 passed / 0 failed (world load 383 ms, ready 615.7 ms).
- Fresh Web QA export (PCK 76,368,044 B): Edge with verified hardware
  acceleration (RTX 2060 SUPER, D3D11) passed legacy 1/1, actions 12/12 and
  saves 5/5.

Battle V2 integration review:
- `core/combat/battle_state.gd` only gains an optional `selected_skill` on
  `snapshot()` (default -1 keeps the old behavior); it feeds the preview without
  mutating the combat selection. No combat math, turn order, AI, rewards or
  encounter rules were changed.
- The world-owned `BattleState` is shared by the V2 presentation; the legacy
  interface is still the flag-off path.

M3.1 presentation improvements (BattleInterfaceV2, BattleStatusV2):
- Victory card: separate Koin/JP rows from the reward ledger and a soft card
  fade-in.
- Break: one-shot gold flash on the intel line when Break starts.
- Target: soft reticle pulse while an enemy target is offered (position stays
  authoritative).
- Active actor: one-shot emphasis when the acting ally changes, plus a glint
  on the current turn marker on each turn transition.
- All animation is skipped when reduced motion is on.

Verification: `BattleV2Smoke` 0 failures at 1280x720 and at 390x844 with
`--large-text`; combat 154/0; modern battle 39/0; save continuity 174/0; PerfRunner
155/0. Defeat presentation in V2 remains unverified, and battle camera and
transition polish stay deferred. No new artwork is required for these changes.
Review archive: `Vector_Valley_M3_Review.zip` (command, skill preview/target,
timing input, victory at both sizes).

## Development preview (local F5)

- `scripts/boot/main.gd` (`_apply_dev_preview`) turns on
  `vector_flow/use_v2`, `vector_flow/use_battle_v2`, and
  `vector_flow/use_exploration_v2` in a normal editor launch. Press F5 to
  use all three V2 interfaces in normal gameplay.
- Gate: only when `OS.has_feature("editor")` and the display is not headless.
  Exported builds, including Web Release, never carry the `editor` feature, so
  production defaults stay false; headless automated suites keep the
  documented defaults (PlaythroughRunner and SaveContinuity instantiate
  `Main.tscn`, so they must not inherit the preview).
- Switch back to legacy: launch with `VV_LEGACY=1` in the environment, or pass
  `-- --legacy` as a user argument (Debug > Customize Run Instances). The
  console prints `[DEV] Interface preview ON/OFF ...` at boot.
- Focused smoke on the current tree (Godot 4.8 Steam): windowed `Main.tscn`
  printed the ON line, `VV_LEGACY=1` printed OFF, headless kept defaults;
  `res://tests/ui/V2ReadinessRunner.tscn` at 1280x720 passed 97 checks with 0
  failures; `res://tests/ui/BattleV2Smoke.tscn` passed with 0 failures (V2
  mounts with the world-owned BattleState, preview/targeting/timing/victory
  ledger and field return). Legacy fallback is still covered by the smoke's
  "V2 defaults off" and "legacy fallback mounts" checks.
- Nothing is committed or pushed; production stays on the legacy default until
  explicit activation.

## M3 Battle Interface V2 checkpoint

- Development Lead approved M2.6 visually. M2.7 comprehensive technical closeout remains assigned to Hermes. M3 started on `godot-engine`, HEAD `081b157`, in the original checkout. The full dirty-tree checkpoint (26 modified, 41 untracked) is in `.godot/m3-20261212-183131/`.
- Battle V2 is opt-in with `ProjectSettings.set_setting("vector_flow/use_battle_v2", true)` before opening battle. `BattleScene` loads the V2 presentation on demand. It mounts the existing arena and timing controls into the new authored layout, and delegates discrete commands to the same world battle controller. The off path keeps the original battle interface and polling inputs.
- New components in `scenes/battle/v2/` and `scripts/battle/v2/`: interface, commands/skills, party/timeline, comparison preview. The root shows enemy HP, discovered weakness, Break, target feedback and results from the existing reward ledger. Combat supports one enemy and automatically chooses the heal recipient. The preview renders authoritative damage/timing/guard/heal values. No combat action currently exposes vector components or coordinate operations.
- Focused component smokes passed for commands, party/status/timeline and damage/guard/heal. The integrated `res://tests/ui/BattleV2Smoke.tscn` passed with zero assertion failures headless, at 1280×720, and at 390×844 with `-- --large-text` (150%). It exercises flag-off fallback, the world-owned battle state, skill preview and cancellation, targeting, timing key input, ledger-backed victory and field return. The two native runs and four representative captures are in `.godot/m3-20261212-183131/final-native/`. The last headless run logged Windows certificate and shutdown resource diagnostics. The final native captures only logged the certificate diagnostic.
- Compact skill details use the focus-following scroll region, so the comparison may sit below the first visible rows at 150%. Optional camera and transition polish is deferred. The latest headless smoke log, `.godot/m3-20261212-183131/final-smoke/run.log`, records zero assertion failures and shutdown diagnostics for 8 ObjectDB instances and 4 resources, with ownership unverified. Native captures passed after the compact result-to-field scale fix. No open implementation blocker is known from the focused runs.
- Both `vector_flow/use_v2` and `vector_flow/use_battle_v2` default to false. They are independent runtime ProjectSettings with false fallbacks and no production overrides. The original checkout holds all changes. Preserve the existing dirty tree and the machine-written `project.godot` diff. Compared to the pre-M3 copy, the current `project.godot` differs only in line endings and blank lines.

### File inventory

| Scope | Added | Modified |
| --- | --- | --- |
| M2.6 menu | `resources/ui/vf_v2_detail_panel.tres`, `scenes/ui/v2/VectorFlowSkillRowV2.tscn`, `scenes/ui/v2/pages/VectorFlowSaveConfirmationV2.tscn`, `Vector_Valley_M2_6_Visual_Polish.zip` | `resources/ui/vector_flow_v2_theme.tres`, the menu/navigation scenes and scripts, all eight page scenes and scripts under `scenes/ui/v2/` and `scripts/ui/v2/`, `tests/ui/run_v2_readiness.gd`, `tools/v2_browser_qa.mjs`, development/parity/status docs |
| M3 battle | `scenes/battle/v2/Battle{Interface,Commands,Status,Vector}V2.tscn`, `scripts/battle/v2/battle_{interface,commands,status,vector}_v2.gd`, `tests/ui/BattleV2Smoke.tscn`, `tests/ui/run_battle_v2_smoke.gd` | `scripts/battle/battle_scene.gd`, `scripts/battle/battle_arena.gd`, `scripts/world/world_controller.gd`, `scripts/world/world_proof.gd`, `core/combat/battle_state.gd`, `scripts/ui/vf_theme.gd`, `scripts/ui/vf_menu.gd`, `scripts/ui/v2/vf_menu_v2.gd`, `docs/AGENT_HANDOFF.md`, `PROJECT_STATUS.md` |

Gear, Jobs, Save and the M2 readiness/browser harness are untracked in Git but already present in the pre-M3 checkpoint. M3 keeps lazy scene loading, the world-owned battle clock, combat rules, turn scheduling, rewards, and the save schema. The snapshot's optional skill index supports preview without mutating the combat selection. Display preferences are session-only.

### Resume and verification for Hermes

1. Use Godot 4.8 Steam from `D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe`. Set `VV_QA_SAVE_ROOT` and `APPDATA` to fresh disposable directories. Run `godot --path . --resolution 1280x720 res://tests/ui/BattleV2Smoke.tscn`, then repeat with `--resolution 390x844` and append `-- --large-text`. The runner starts on the default path and opts into Battle V2 in process.
2. Complete the M2.7 technical closeout and run the combat/world regressions. Exercise actual keyboard and pointer focus, scrolling at 100/125/150%, skill/Boost/guard, timing and dodge/parry, defeat, trainer and late-game rewards, repeated battle/world returns, and each flag separately and together. Check the headless shutdown diagnostics against the legacy baseline and verify lifecycle and performance.
3. Export fresh Web QA and verify legacy and Battle V2 from ordinary encounters. Enable the battle flag through a QA-only runtime fixture when needed. The M2.6 browser results below predate M3.
4. Fix any confirmed blockers in the responsible presentation component, then repeat the affected smoke case. Defer optional camera/transitions and default activation until after review. M2 menu cue listening remains a human check.

No new artwork is required for the implemented M2.6 or M3 interfaces. Existing production requests remain in [ASSET_PRODUCTION_REQUESTS.md](ASSET_PRODUCTION_REQUESTS.md).

## M2.6 visual polish checkpoint

- Work is in the original checkout on `godot-engine`, HEAD `081b157`. Starting status, binary diff, and copies of the 26 modified and 37 untracked files are in `.godot/m26-20261212-180723/`. The M2 working tree was the baseline.
- The eight pages are scene instances in the shared menu. The Inspector exposes contextual page membership and desktop split ratios. Regu and Perlengkapan reserve a portrait column, Inventori and Skill & Job use a smaller illustration, and Jurnal, Peta, Simpan and Setelan use the full content column. Compact uses the top rail and page scrolling.
- Native visual review complete on the updated source. Final V2 sequence passed **97/97 at 1280×720** and **94/94 at 390×844**, including fit at 100%, 125% and 150%, actual input, authoritative equipment values, save/load and Cancel-first modal behavior. Captures and logs are under `.godot/m26-20261212-180723/final-native/`. `Vector_Valley_M2_6_Visual_Polish.zip` contains 26 before and 32 after captures plus a README.
- Targeted reruns under `targeted/`: Vector Flow UI 271/0, Save Continuity 174/0, PerfRunner 151/0. World load 362.0 ms against the 500 ms budget, ready 719.4 ms. The performance run retained the established 4 ObjectDB / 2 resource shutdown diagnostic. The native sandbox also logged a Windows certificate store diagnostic.
- Page edits cover Regu HP/stats and progression density, Gear comparison columns, reusable skill rows and mastery, inventory recovery/stock, quest cards, enlarged route map and region preview, slot metadata and themed exclusive modal, and settings columns, controls and volume readouts. Changed files are the eight page scripts and scenes, shared menu/navigation scenes and scripts, shared theme, `VectorFlowSkillRowV2.tscn`, `VectorFlowSaveConfirmationV2.tscn`, `vf_v2_detail_panel.tres`, native readiness and browser harness, and the four status/handoff documents.
- Fresh Web QA exported successfully to `.godot/m26-20261212-180723/final-web/web/` (PCK 76,318,772 bytes, WASM 32,012,415 bytes, empty stderr). Edge 158.0.4370.61 identified NVIDIA RTX 2060 SUPER via ANGLE/D3D11. Final hardware pass **32/32**, zero runtime errors, exit 0. Report and screenshots are in `final-web/edge-hw-final/`. Idle RAF p50/p95 was 5.6/5.6 ms for both the world and V2 in headless Edge. The gear scroll test now uses 150% at compact size, where it exercises pointer scrolling, cancels without equipping, and closes via the on-screen control.
- Final Git state remains `godot-engine` at `081b157`, six commits ahead of the local remote-tracking ref, 26 modified and 41 untracked entries with nothing staged. The `project.godot` SHA-256 matches the pre-M2.6 copy. V2 remains opt-in.
- Development Lead has visually approved M2.6. Hermes owns M2.7 technical closeout. At compact size or larger text scale, long pages use focus-following vertical scroll. Menu cue listening and production activation remain separate decisions.
- The original Godot 4.8 Steam binary and its matching Web templates were found in the Steam installation. QA uses disposable native save and APPDATA roots. No new artwork was requested.

## Checkpoint

- Milestone M2, Vector Flow V2 final QA and production readiness.
- Source checkout: E:/Tugas/Sem 3/Allin-PR/Tubes/vector-valley-godot. Branch godot-engine, HEAD 081b15705fa73a6273428ffd9ac887e7e0add801, six commits ahead of the locally recorded origin/godot-engine.
- The source checkout was read-only to this Codex session. Changes were implemented against a copy of its complete working source. The original tracked diff is in baseline/hermes.patch and the tracked/untracked inventory is in baseline/git-status.txt next to the copy. The source checkout and project.godot were preserved byte for byte for changed paths. The patch is relative to Hermes's existing dirty tree, which already includes the three new page scenes/scripts. No commit, push or engine migration was made. A scratch copy of the final reports and captures is bundled as Vector_Valley_M2_Evidence.zip.
- Runtime under test: Godot 4.8.stable.steam.6b1d9928d, GL Compatibility, matching 4.8 Web template. The prior handoff cited 4.7.2. The source project already declares 4.8. A change of production engine has not been approved.
- Production verdict: **NOT READY FOR PRODUCTION**. The integrated candidate passes native V2 and the requested native regressions. World scene loading still exceeds the repository's performance budget. Keep the existing V2 opt-in and legacy default.
- **Integrated locally on 2026-12-12** into the actual checkout (`godot-engine`, HEAD `081b157` + dirty tree) with `git apply`, after `git apply --check --whitespace=error-all` passed. `project.godot` was not touched. The local perf gate now passes and the exit diagnostics were traced and fixed; see "Local M2 completion" below. No commit or push was made.

## Implementation

- Menu/navigation scenes and scripts: two-column portrait rail, persistent visible Close control, page scroll reset, keyboard focus on entry, cancelled transitions, event-driven selection wedge, and live location and active slot metadata.
- Regu, Peta, and Jurnal: focusable member choices, secondary job display, map preview spacing and wrapped content at high text scale.
- Gear, Jobs, Inventory, Save, and Settings: preserved the three existing responsive action rows, fixed inventory result wrapping, compacted skill lock feedback, closed portrait confirmation clipping, made cancel the initial modal focus, fixed the saved-region label in both UI versions, and retained 125%/150% text scale through world resize callbacks. All actions still use the authoritative services.
- The only world-script changes are UI scale ownership while V2 is open and a Web QA-only fixture. Preserved combat, rules, save schema, content, and canonical art.
- V2ReadinessRunner exercises the production world and menu scenes. The Web QA preset query ?vf2=1 opts in, and __vvV2Snapshot() queries current UI state without a polling loop. Web Release has no QA opt-in.

## Native verification

| Suite | Actual result | Exit |
| --- | --- | --- |
| Vector Flow UI | 271 checks, 0 failures | 0 |
| Combat | 154 checks, 0 failures | 0 |
| Modern Battle | 39 checks, 0 failures | 0 |
| Mathematics | 199 passed, 0 failed | 0 |
| World | 444 passed, 0 failed | 0 |
| Main Playthrough | Ending reached, 5/5 battles won, 3,411 ticks | 0 |
| Full Playthrough | Ending reached, 5/5 battles won, 9,218 ticks | 0 |
| RPG UI | 67 checks, 0 failures | 0 |
| Save Continuity | 174 checks, 0 failures | 0 |
| V2, 1280×720 | 78 checks, 0 assertion failures | 0 |
| V2, 390×844 | 78 checks, 0 assertion failures | 0 |
| PerfRunner | 148 passed, 1 failed. World cold load 1,047.2 ms, budget 500 ms | 1 |

V2 integration QA used real keyboard actions, a mouse click on Close, the production feature gate and the same slot store under a disposable native root. The storage probe also confirmed that user:// resolved under the redirected APPDATA directory. It checked eight-page layout and scroll bounds at 100% and 150%, preview/cancel/equip/unequip, talisman, available and insufficient JP, secondary job, tonic buy/use, overwrite Escape, clear confirm, legacy fallback and per-slot restoration. Restored state includes equipment, talisman, skills and JP, secondary job, HP, inventory, non-default journal discovery and puzzle progress, field clue history and position. The V2 native runs emitted world renderer/resource leak diagnostics on shutdown. The baseline PerfRunner also emitted CanvasItem and resources-in-use warnings. The current logs do not attribute a leak to V2.

The initial baseline performance run had 3 threshold failures. The final run met the staging slice and ready-time budgets. Its legacy menu churn probe held at 16 nodes and 129.29 MiB across 20 cycles. This probe measures the legacy menu. The V2 path removed steady-state per-frame wedge updates. Browser timings use headless SwiftShader and are not representative of GPU-accelerated production hardware.

## Web QA and visual evidence

- Native evidence: evidence/native-1280-r2 and evidence/native-390-r2 next to the working copy. Each includes eight page PNGs, three action states, a 150% settings screenshot and the overwrite confirmation. Complete suite logs and status file are in evidence/.
- Fresh Web QA: web-final-r2/index.html and companion files. Exit 0, exporter stderr empty. PCK 76,295,448 bytes, WASM 32,012,415 bytes. Loopback HTTP is required. The local browser run uses raw transfer.
- Windows Edge, isolated temporary browser profile, random loopback origin and independent browser contexts. IndexedDB isolation is based on observed data state. VV_QA_SAVE_ROOT is used only for native isolation.
- Actual Chromium pointer input opened all eight pages at both resolutions on the final build. See evidence/web-browser-final/browser-report.json. The first combined run lost the browser's DevTools socket during later actions, so functional and storage flows were rerun in short independent cases. The action lane exercised party keyboard/pointer controls, equipment and talisman, unavailable and available JP, secondary job, tonic buy/use beside Pedagang Titik, Settings, map chips, and narrow gear scrolling and closing. The separate save/isolation lane finished with six passes and exit 0 on the visual build before the final slot-label correction. It proved modal cancellations, complete reload and title Continue, a clean second context on the same origin, and flag-off fallback.
- A later visual review found a real label bug. Both save pages decoded the legacy stage string and displayed Kampung Vektor for a Pasar Titik slot. The label now uses the recorded map id. The new native assertion passes in both sizes, and both the legacy UI and Save Continuity suites were rerun with exit 0. The r2 Chromium saves lane passed all five cases with exit 0, including the new Pasar Titik label, full save payload, confirmation and cancellation, complete state restoration and page reload, and independent same-origin context isolation. See evidence/web-browser-r2-saves/browser-report.json. The separate r2 legacy lane passed 1/1, exit 0, via real Enter and M without the opt-in URL parameter. Both r2 browser reports recorded zero runtime errors. No serialization changed.
- One software-rendered browser sample recorded title-ready at about 1.45 s, world animation-frame p50/p95 at 44.5/55.5 ms, and menu at 72.3/83.4 ms. Another QA browser was active during that sample. A hardware-rendered performance pass remains open.

## Reproduction

With an actual writable source checkout, apply Vector_Valley_M2.patch to the Hermes snapshot described above. First run git apply --check --whitespace=error-all Vector_Valley_M2.patch. Recheck git status and keep the existing project.godot change. The patch already passed that validation against the source tree. Confirm clean QA roots before each run.

Set VV_QA_SAVE_ROOT and APPDATA to uniquely named directories under a disposable local test root and create them before launching. In the commands below, godot means the matching 4.8 Godot executable. Use a fresh engine cache or import with godot --headless --path . --import when needed.

- Native V2: godot --path . --resolution 1280x720 res://tests/ui/V2ReadinessRunner.tscn -- --shot-dir=<evidence-dir>. Repeat with 390x844 and its own root and shot directory.
- Core tests: godot --headless --path . res://tests/ui/TestRunner.tscn, res://tests/combat/CombatTestRunner.tscn, or res://tests/ui/ModernBattleRunner.tscn.
- Math and world: godot --headless --path . -s res://tests/math/run_tests.gd or -s res://tests/world/run_tests.gd.
- Playthrough: godot --headless --path . res://tests/world/PlaythroughRunner.tscn -- --plan=main. Repeat for full.
- Additional: res://tests/rpg/RpgUiTestRunner.tscn, res://tests/ui/SaveContinuityRunner.tscn, res://tests/perf/PerfRunner.tscn. Run PerfRunner alone for a load-time comparison.
- Export: create the output directory and run godot --headless --path . --export-release "Web QA" <output-dir>/index.html. Retain stderr because Godot can exit 0 while reporting export errors. Validate that both WASM and PCK files are present.
- Browser: run node tools/v2_browser_qa.mjs <output-dir> <evidence-dir> [all|actions|saves|legacy]. Use separate evidence directories and short runs for each. The combined run hit a DevTools connection loss on this host. The harness owns disposable loopback HTTP and a temporary browser profile. VV_QA_CHROME can select a Chromium executable. On this host Edge worked, while Chrome's sandboxed Crashpad process failed.

## Local M2 completion (integrated checkout, 2026-12-12)

Patch integration: `Vector_Valley_M2.patch` applied with `git apply` to the
dirty `godot-engine` checkout at `081b157` after
`git apply --check --whitespace=error-all` passed. `project.godot` was left
untouched (its uncommitted 4.8 rewrite is machine-written). A non-destructive
recovery checkpoint of the pre-patch tree is in
`E:/Tugas/Sem 3/Allin-PR/Tubes/work-handoff-backup/` (`hermes-tracked.patch`,
`stash-commit.txt`, copies of the untracked V2 page files).

Environment: Godot 4.8.stable.steam.6b1d9928d
(`D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe`),
GL Compatibility, disposable `VV_QA_SAVE_ROOT` and `APPDATA` per run.

### Performance

The local PerfRunner reproduced the recovered failure before the fixes:
world load 698.7/879.8 ms (budget 500), ready 870.2/733.4 ms,
148 passed / 1 failed.

Profiling (`tests/perf/ProfileWorldLoad.tscn`, added as a dev tool) showed
the world load is almost entirely GDScript compilation of `world_proof.gd`'s
dependency graph, not scene resources: `world_proof.gd` alone took 891.5 ms
while the remaining world-scene dependencies were ~15 ms. Isolated loads:
BattleScene.tscn 268.0 ms (`battle_scene.gd` alone 233.7), world_controller
243.7, RpgSession 130.1, world_state 74.6, world_view 74.2, story_director
71.5, vector_puzzle 53.2, KristalTimur.tscn 38.0.

Causes: `preload()` inside functions is still compile-time, and typed/`is`
references to global classes (`BattleScene`, `CinematicPlayer`, `VfMenuV2`)
compile those scripts too. `menu_layer is VfMenuV2` alone pulled in the whole
V2 menu graph (eight page scenes, theme, artwork).

Fixes in `scripts/world/world_proof.gd`:
- Battle, cinematic and vector puzzle load on first use via cached `load()`;
  loose `Control`/`Node` types keep the global classes out of the world
  compile graph.
- `_menu_is_v2` is set from the chosen hub path instead of
  `menu_layer is VfMenuV2`; V2 scale ownership behavior is unchanged.

After: world scene load 503-536 ms standalone (was 891-943); PerfRunner world
load 361.6-369.9 ms, ready 655.4-678.3 ms, battle 172.1-186.0 ms, staging
largest slice 192-196 ms. PerfRunner: 149 passed, 0 failed, exit 0, stable
across four runs.

### Resource lifecycle

The exit diagnostics were not engine noise. `scripts/world/region_layout.gd`
kept duplicated detached `Decor`/`VisualTerrain` template Nodes in
dictionaries; Nodes are not RefCounted, so freeing the world never freed them
(or their TileSet/TileData). Fix: templates are freed on overwrite, on
`load_all()`, and inline in `_notification(NOTIFICATION_PREDELETE)` (inline
because a method call on self can fail during predelete).

PerfRunner exit diagnostics: 600 CanvasItem RIDs -> 0, 1537 ObjectDB
instances -> 4, 46 resources in use -> 2. The remainder is two
`AudioStreamWAV` streams plus their playbacks still owned by the AudioService
autoload at exit (a title-only run shows the same audio leftovers): audio
shutdown state, not node/resource ownership. Static memory fell as a side
effect (menu cycle 129.29 -> 104.81 MiB, region traversal 158.40 -> 138.88
MiB).

### Regression results (local integrated tree)

| Suite | Result |
| --- | --- |
| Vector Flow UI | 271 checks, 0 failures |
| Combat | 154 checks, 0 failures |
| Modern Battle | 39 checks, 0 failures |
| Mathematics | 199 passed, 0 failed |
| World | 444 passed, 0 failed |
| Region layout | 671 passed, 0 failed |
| Region terrain | 335922 passed, 0 failed |
| RPG UI | 67 checks, 0 failures |
| Save Continuity | 174 checks, 0 failures |
| V2 1280x720 | 78 checks, 0 failures |
| V2 390x844 | 78 checks, 0 failures |
| Main Playthrough | PASS, ending reached, 5/5 battles, 3411 ticks |
| Full Playthrough | PASS, ending reached, 5/5 battles, 9218 ticks |
| PerfRunner | 149 passed, 0 failed |

### Browser QA (fresh export)

Fresh `Web QA` export from the integrated tree: exit 0, empty stderr, PCK
76,291,288 bytes, WASM 32,012,415 bytes. Windows Edge, harness-isolated
profile and disposable loopback origin (SwiftShader software rendering):
actions lane 12/12 PASS, saves lane 5/5 PASS, legacy fallback 1/1 PASS, no
runtime errors in the reports. Hardware-accelerated browser performance
remains unmeasured.

### Remaining defects and gates

- V2 is still opt-in (`vector_flow/use_v2` default false); production
  activation needs Development Lead review.
- Hardware-GPU browser performance is unverified; the harness uses
  SwiftShader.
- Menu cue audio audibility needs a listening check.
- `project.godot` keeps the uncommitted machine-written 4.8 rewrite.
- Nothing was committed or pushed in this pass.

## Final acceptance (2026-12-12, hardware browser pass)

- Browser: Edge 158.0.4370.61, headless=new, GPU verified from the real WebGL
  context: `ANGLE (NVIDIA, NVIDIA GeForce RTX 2060 SUPER (0x00001F06)
  Direct3D11 vs_5_0 ps_5_0, D3D11)`. `VV_QA_HW=1` in `tools/v2_browser_qa.mjs`
  drops SwiftShader and logs the renderer (`gpuInfo`); the default stays
  SwiftShader.
- Full hardware lane (`VV_QA_HW=1 ... all`): 32/32 cases PASS, zero runtime
  errors, at 1280x720 and 390x844. RAF p50/p95: world idle 5.6/5.6 ms, V2 idle
  5.6/5.6 ms (headless has no vsync; this is unthrottled frame cadence, not a
  display FPS claim). The recovered SwiftShader sample was 44.5/55.5 ms world
  and 72.3/83.4 ms menu.
- First-use vs warm activation (fresh process, isolated loads): V2 menu
  305/6 ms, BattleScene 225-360/30 ms, KristalTimur 31-45/2 ms, vector puzzle
  34-42/0 ms. Through the real world: first V2 menu open 245-261 ms, later
  opens 70-77 ms. Ten open/close cycles: nodes 499 -> 499, memory
  123.77 -> 123.77 MiB (no accumulation).
- The lazy-load optimization is a genuine startup win (world load no longer
  pays battle/menu/cinematic compilation), with bounded one-time first-use
  hitches instead. No black frames, missing assets or input failures were
  observed in the hardware browser lane or the playthroughs.
- Audio (static review only, listening unavailable): one shared `ui_click`
  cue via `AudioService.click()`; a fixed round-robin SFX voice pool, so no
  player accumulation. `cue(kind)` currently ignores `kind` (select, confirm
  and back sound identical) and V2 navigation/open/close emit no cue. These
  are presentation limitations, not defects; a listening checklist is in the
  final report. The 4 ObjectDB / 2 resources left at exit are AudioService
  playbacks, not ownership leaks.
- Export isolation: Web QA preset `custom_features="qa_bridge"`, Web Release
  `custom_features=""`; every QA hook is gated by
  `OS.has_feature("web") and OS.has_feature("qa_bridge")`. A fresh Web
  Release export contains no `qa_bridge` string (Web QA PCK contains one).
- Visual review package: `Vector_Valley_M2_Final_Review.zip` in the project
  root (26 native captures at 1280x720 and 390x844 plus README).

## Next

1. Review the integrated diff with the Development Lead, then commit/push when
   authorized.
2. Run a hardware-accelerated browser pass and listen to the menu audio
   changes; decide whether `vector_flow/use_v2` becomes the default.
3. Only after that, start M3 Battle Interface V2.
