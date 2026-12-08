# DEVELOPMENT_ROADMAP.md

Peta jalan Vector Valley menuju JRPG HD-2D bergaya profesional, disusun dari audit kode dan aset yang ada (bukan dari asumsi). Satu fase dikerjakan pada satu waktu.

## Kondisi Awal (Audit Singkat)

Sudah ada dan bekerja:
- Mesin Rust/WASM: 8 peta terhubung, portal dua arah, gerbang/lempeng, peti, peti dorong, musuh, pengawas, opsi dialog, aksi jalur (Selidik, Kutil, Pulihkan, Istirahat, Lapor), flag cerita, jurnal wilayah, kamera.
- Pertarungan berbasis giliran: turn order, kelemahan, Break, Boost, AP/BP, timing serangan/parry/elak, efek status (Bakar, Racun), bos Prisma, suara per karakter.
- Progresi: job utama + sekunder, perlengkapan, talisman, JP dan level job.
- Antarmuka: mode satu layar, menu ekspedisi berhalaman, dialog perkamen, HUD regu/wilayah/catatan bab, layar penuh, kontrol sentuh.
- Server: Axum + SQLite (login dan simpan posisi/peta/flag panggung).
- Aset: pixel art dari pipeline Aseprite, portrait SVG, ikon, ornamen SVG, tekstur SDXL orisinal.
- Tes: 74 tes Rust, 46 tes JavaScript.

Belum ada / masih lemah:
- Layar judul belum terpisah dari autentikasi; belum ada menu utama (New Game/Continue/Pengaturan/Kredit/Keluar).
- HUD in-game belum punya minimap, quest tracker, dan prompt interaksi di dalam viewport.
- Pertarungan masih berupa panel samping, belum arena dengan turn order di atas dan command di bawah.
- Belum ada angka damage melayang, transisi pertarungan, layar kemenangan, bestiary, inventori, pedagang, peta dunia, slot simpan, pohon skill.
- Temuan playtest: petunjuk "A / Spasi" menyesatkan (A = gerak kiri), pertarungan bisa langsung terpicu lagi setelah menang, skill tak terjangkau bisa jadi pilihan awal, Boost "0/0" tanpa batas jelas, kolom sandi tanpa tombol lihat.
- Audio hanya bisukan; belum ada pengaturan volume, ambience, atau crossfade.

Batasan sesi: `qa_menu.zip` tidak ditemukan di proyek maupun folder pengguna, jadi rujukannya adalah tiga gambar konsep yang dikirim. Playwright tidak terpasang; QA browser memakai Chromium/CDP.

## Prioritas Global

- P0: wajib untuk terasa seperti game, bukan prototipe.
- P1: memperdalam sistem dan isi.
- P2: pemolesan seni dan konten tambahan.

## Status Pelaksanaan

Fase 2 (UI): selesai.
- [x] Menu judul terpisah dari autentikasi (Masuk, Panduan, Kredit).
- [x] Alur judul Lanjutkan / Game Baru / Pilih Slot / Pengaturan, konfirmasi sebelum menimpa slot, metadata slot dari simpanan lokal, suara pilih/konfirmasi/kembali, dan navigasi panah/Enter/Esc dengan fokus terlihat.
- [x] HUD in-game: minimap, catatan misi, prompt interaksi, status regu.
- [x] NPC menoleh ke pemain saat didekati; teks dialog muncul bertahap dan Konfirmasi mempercepatnya; fokus berpindah ke aksi pertarungan yang relevan per fase.
- [x] Pratinjau perubahan stat perlengkapan pada label pilihan (mis. ATK 12 → 16) dari data mesin.
- [x] Arena pertarungan: urutan giliran di atas, perintah di bawah.
- [x] Menu halaman Jurnal, Bekal, Job, Status, Setelan.
- [x] Petunjuk tombol diperbaiki, pesan duplikat dihapus, skill terjangkau dipilih otomatis, batas Boost jelas.
- [x] Volume utama tersimpan dan responsif di 360-2560 px.

Fase 3 (visual): sebagian.
- [x] Warung pasar dan lentera pelabuhan sebagai properti lingkungan.
- [x] Air beranimasi yang menyambung antar petak, buih di tepi darat, daun teratai, dan detail tanah per wilayah (rumpun, kerikil, gelagah); semua animasi lingkungan membeku saat gerak berkurang.
- [ ] Animasi sprite karakter, peningkatan tileset, cuaca, latar pertarungan.

Fase 4 (pertarungan)
- [x] Angka damage dan pemulihan muncul dari perubahan HP. Kemenangan tampil di arena dan transisi kembali ke eksplorasi memakai fade.
- [x] Ringkasan hadiah kemenangan (koin dan JP) berasal dari data mesin; hadiah diberikan sekali dan tidak bisa terpicu ganda.
- [x] Animasi idle, serang, casting/pemulihan, reaksi kena, efek skill, target ancang-ancang, dan jeda aman tersedia di build.
- [ ] Penyetelan Break, Boost, dan AP berdasarkan data dari beberapa pemain. Nilai mekanik yang ada tetap dipakai setelah uji regresi.

Fase 5 (sistem RPG)
- [x] Tiga slot per akun. Data server lama tetap memakai Slot 1. Preferensi perlengkapan, JP, job, dan jurnal lama di browser tetap terbaca di Slot 1.
- [x] Inventori koin dan tonik. Menang memberi koin. Pedagang Titik menjual tonik, dan tonik memulihkan anggota regu yang paling terluka.
- [x] Peta jalur wilayah yang sudah ditemukan dan bestiary yang mencatat kelemahan terungkap. Keduanya tersedia di Jurnal.
- [x] Empat skill penguasaan terbuka masing-masing pada 12 JP job utama.
- [x] Pohon skill job: dua skill tambahan per job (5 JP lalu 7 JP dengan prasyarat), ditampilkan di menu Job dengan tombol yang bisa diakses papan ketik. JP terpakai diturunkan dari skill yang dipelajari sehingga tidak bisa dipakai ganda; simpanan job v1 lama tetap terbaca sebagai "tanpa skill pohon".
- [x] Misi Arus di Dermaga. Pemain menyelesaikan hasil kali titik di dekat Kapten Perahu, menghadapi Arus Penjaga, lalu kembali melapor. Progres puzzle, bos, hadiah, dan inventori ikut disimpan ke slot aktif.

Fase 6 (audio)
- [x] Pengaturan volume utama, musik, dan efek. Musik eksplorasi memakai ambience sintetis per wilayah dan crossfade saat masuk atau keluar pertarungan.
- [ ] Verifikasi lengkap lisensi aset lama. Sprite, tile, dan ikon punya sumber atau generator lokal di `assets/aseprite/`. Musik dan ambience baru disintesis di `public/audio.mjs`. Kredit di layar judul mengatribusikan karya ke tim. Metadata atau dokumen sumber yang mengonfirmasi lisensi starter, model pembuat raster sebelumnya, serta hak distribusi aset lama tidak ditemukan di folder proyek.

Fase 7 (QA)
- [x] Paket WASM dibangun ulang. 121 tes Rust dan 77 tes JavaScript lulus.
- [x] Alur browser dengan sesi simulasi: judul → login → Kampung Vektor → dialog Kakek Vektor → pertarungan di Hutan Titik → kemenangan → permintaan simpan slot aktif. Metadata slot tampil di layar judul setelah simpan.
- [x] Uji API simpan/muat pada instance server dan database terpisah: Slot 2 menyimpan pos, peta, dan stage_state lalu termuat identik; Slot 1 dan 3 tidak tertimpa; simpan tanpa sesi atau dengan slot salah ditolak 401.
- [x] Emulasi ponsel 360x800 dengan sentuhan: tidak ada luapan, kontrol arah tampil dan merespons tanpa error. Tangkapan layar QA tersimpan di E:/AI/qa-vector-valley.
- [x] Uji API di SQLite terpisah dengan akun uji. Slot default tetap membaca data Slot 1. Slot 2 dan 3 tidak saling menimpa. Login salah, slot di luar rentang, simpan tanpa sesi, dan simpan dengan slot yang salah ditolak.
- [x] Uji Edge di 1280 × 800 dan emulasi sentuh 360 × 800. Lulus untuk login, WASM, simpan, Jurnal, inventori, pembelian, puzzle, pertarungan, damage, kemenangan, bestiary, tabrakan dinding, dan pengaturan volume. Konsol build baru bersih. Tangkapan sebelum dan sesudah tersedia.
- [ ] Validasi pada perangkat ponsel fisik dan akun pengguna yang sudah ada. Pengujian memakai profil Edge terisolasi dan akun uji.

## Fase 8: Fondasi Dunia (kamera dan kampung besar)

Selesai (branch hd2d, 2026-12-08):
- Dimensi peta per lokasi: `MapDef.w`/`MapDef.h` dengan grid baris-slice. Delapan peta lama tetap 15x10 petak.
- Kamera overworld: lapisan dunia berukuran peta (`world_buf`), jendela kamera disalin ke buffer layar 240x160 tiap frame, kamera mengikuti pemain dengan lerp dan batas tepi peta, culling hanya petak terlihat, dan lapisan layar (atmosfer wilayah, kilat damage, bingkai deteksi, bar HUD) terpisah dari lapisan dunia. Peta 15x10 menghasilkan kamera nol sehingga tampilan lama tidak berubah.
- Kampung Vektor diperluas menjadi 64x48 petak (1024x768 px): inti lama dipertahankan apa adanya, distrik pasar di timur laut, alun-alun selatan, blok perumahan dengan fase blok berbeda, kolam tenggara, kebun bunga barat daya, rumpun pohon deterministik, dan gerbang Hutan Titik di tepi selatan.
- Tujuh NPC baru (Penjaga Gerbang, Petani Kebun, Ibu Pasar, Anak Alun, Tukang Kayu, Musafir, Pengelola Kolam) dan dua papan distrik. Portal kampung-hutan berpindah ke (160, 752, 32, 16); kedatangan dari hutan ke (168, 736).
- Toolkit di `tools/`: `validate_maps.py` memeriksa dimensi, rentang tile 0..=11, spawn, batas portal, keterjangkauan BFS dari spawn, dan duplikat entitas; `genmap.py` menghasilkan literal Rust deterministik per seed (template grassland, forest, lake). Validator lulus untuk kedelapan peta.
- Minimap menyesuaikan peta besar: baris dan rasio mengikuti w x h, jarak sel nol untuk peta lebar agar sel tidak menyusut ke nol piksel.
- Resolusi internal 480x320: `SCALE` di `lib.rs` memperbesar framebuffer fisik 2x sementara tata letak permainan tetap logis 240x160. Primitif `gfx` mengalikan koordinat dan indeks aset; kamera menyalin jendela 480x320 dari lapisan dunia yang juga 2x. Aset sprite/tile kini 32px (grid genap identik dengan desain 16px lama, piksel ganjil berisi detail subpiksel), kanvas `index.html` 480x320, dan renderer lapangan JS memakai ukuran fisik dengan kamera tetap logis.
- Tujuh peta lain diperluas dengan inti lama 15x10 tetap di (0,0) apa adanya: Hutan Titik 160x160, Danau Titik 96x96, Gua Proyeksi 96x96, Reruntuhan Resonansi 96x96, Menara Prisma 96x96, Pasar Titik 96x96, Pelabuhan Titik 96x96. Bukaan di tepi inti menyambung ke wilayah baru; desain dibuat deterministik oleh `tools/expand_maps.py` (mode pratinjau ASCII dan `--apply`, inti lama dilindungi sehingga perluasan bisa berlapis). Wilayah baru berisi set piece per region dan beberapa musuh tambahan di hutan/danau/gua/menara yang ditambahkan di AKHIR daftar agar bit `e=` simpanan lama tetap valid. Minimap kini menggabungkan sel per blok (maksimal 48x48) dan `bindMinimap` dibatasi 200 ms agar peta besar tidak membanjiri DOM.
- Spawner musuh acak di wilayah liar: `spawn_random_enemy()` di engine dipanggil halaman game tiap 9 detik, maksimal 3 musuh dinamis per peta, hanya di peta 1-5 (kampung, pasar, dan pelabuhan tetap aman). Posisi acak deterministik per frame, minimal 120 px dari pemain, tidak di dinding, dan tidak dekat portal/NPC/entitas lain. Musuh dinamis tidak memakai bit `cleared_enemies` sehingga simpanan lama tetap kompatibel.
- Living world dasar: jam dunia dengan siklus siang-malam dan tint layar (`clock.rs`, HUD `#clock`), jadwal harian enam NPC yang berpindah posisi mengikuti jam termasuk rentang lintas tengah malam (`schedules.rs`), dan satwa liar ambient kupu-kupu/kunang-kunang/burung di sekitar pemain (`wildlife.rs`). Dikerjakan paralel oleh tiga subagen di worktree terpisah lalu digabung; 152 tes Rust dan 84 tes JavaScript lulus, QA browser memverifikasi jam 08.00 ke 21.00 dengan kecerahan turun 132 ke 92 dan 10 satwa aktif.
- Paket aset baru (`asset_pack/`, 18 master Aseprite) dipakai penuh lewat `assets_pack.rs` hasil `tools/import_asset_pack.py`: karakter pemain 24 frame dan empat NPC HD, tileset per wilayah (Kampung 16 frame, Hutan/Danau/Gua 12), properti/lingkungan khas wilayah, dan lima efek animasi (air, rumput, lentera, kristal, daun) lewat `tiles_gfx.rs`, `props_gfx.rs`, dan `effects_gfx.rs`. Sprite pertarungan masih memakai art lama.
- Verifikasi: 132 tes Rust (lima di antaranya tes kamera) dan 82 tes JavaScript lulus; WASM dibangun ulang; QA browser pada localhost:3000 mencakup login, kampung tampil dengan rumah/jalan/bunga/NPC, kamera bergerak saat pemain berjalan barat-timur, simpan-muat mengembalikan posisi (13,6), tampilan 360x800 tanpa luapan, dan tidak ada galat konsol. Sesi resolusi: buffer WASM 480x320x4 terisi penuh (614.400 bita, semua piksel opak) untuk kampung, pertarungan, dan pertarungan dipicu lewat posisi musuh; kamera bergeser pada peta 64x48; renderer lapangan JS penuh juga dijalankan dengan frame asli 480x320. Sesi perluasan peta: validator 8/8 (termasuk musuh baru yang terjangkau).

Belum dikerjakan pada fase ini:
- Interior gedung, pedagang, dan jadwal harian NPC di kampung.
- Target skala paling besar (hutan 256x256, wilayah liar 512x512) menunggu rendering per chunk: `world_buf` mengalokasikan seluruh peta 2x, jadi 160x160 sudah ~104 MB (terverifikasi di browser: memori WASM ~150 MB) dan 512x512 akan butuh ~1 GB.
- Sumber `.aseprite` kini 32px, sejajar dengan PNG hasil `redraw_assets.py` (dikonversi lewat Aseprite MCP, `aseprite-ai-artist`, Aseprite Steam di G:\SteamLibrary). Pipeline build tetap Python: `redraw_assets.py` -> `gen_assets_rs.py`.
- Detail aset 32px masih hasil perbesar 2x desain 16px + penyempurnaan subpiksel di grid ganjil, belum gambar ulang tangan penuh. Master desain asli 16px tetap ada di riwayat git.
- Spritesheet karakter dan musuh beresolusi lebih tinggi; pipeline Aseprite sudah ada di `assets/aseprite/`.

## Fase 2: Perombakan UI

| Tugas | Prioritas | Kompleksitas | Dependensi | Dampak |
|---|---|---|---|---|
| Pisahkan layar judul (menu utama) dari form login/masuk | P0 | M | - | Tinggi |
| Tambah HUD in-game: minimap, quest tracker, prompt interaksi | P0 | L | Mode satu layar | Tinggi |
| Ubah pertarungan menjadi arena: turn order atas, command bawah, party HUD samping | P0 | L | - | Tinggi |
| Perbaiki petunjuk tombol (A vs Spasi) dan pesan duplikat | P0 | S | - | Sedang |
| Default skill yang terjangkau + indikator batas Boost | P0 | S | - | Sedang |
| Rancang menu karakter, inventori, jurnal, setelan yang konsisten | P1 | M | Design system | Sedang |
| Responsif: validasi 360, 740, 1280, 1920, 2560 | P1 | M | Semua UI | Sedang |
| Tombol lihat sandi dan petunjuk akun baru di login | P1 | S | - | Rendah |

## Fase 3: Perombakan Visual

| Tugas | Prioritas | Kompleksitas | Dependensi | Dampak |
|---|---|---|---|---|
| Tulis style guide pixel art orisinal | P1 | S | - | Sedang |
| Perbaiki sprite karakter dan animasi jalan/serang/idle | P1 | L | Style guide | Tinggi |
| Tingkatkan tileset kampung dan hutan, tambah properti lingkungan | P1 | L | Style guide | Tinggi |
| Tambah pencahayaan, bayangan, kabut, cuaca, partikel | P2 | M | Tileset | Sedang |
| Latar pertarungan dan sprite musuh lebih kaya | P2 | M | - | Sedang |
| Jaga rendering pixel-perfect | P0 | S | - | Tinggi |

## Fase 4: Pemolesan Pertarungan

| Tugas | Prioritas | Kompleksitas | Dependensi | Dampak |
|---|---|---|---|---|
| Angka damage melayang | P0 | M | - | Tinggi |
| Transisi masuk/keluar pertarungan dan layar kemenangan | P0 | M | - | Tinggi |
| Animasi serang, casting, idle, reaksi kena | P1 | L | Sprite baru | Tinggi |
| Efek visual skill | P1 | M | - | Sedang |
| Indikator aksi musuh yang lebih jelas | P1 | S | - | Sedang |
| Jeda aman pasca-pertarungan | P0 | S | - | Sedang |
| Seimbangkan Break/Boost/AP dari data pemain | P2 | M | Uji main | Sedang |

## Fase 5: Sistem RPG

| Tugas | Prioritas | Kompleksitas | Dependensi | Dampak |
|---|---|---|---|---|
| Inventori dan pedagang | P1 | L | UI Fase 2 | Tinggi |
| Peta dunia dan bestiary | P1 | M | UI Fase 2 | Sedang |
| Slot simpan (pertahankan data lama) | P0 | M | Server | Tinggi |
| Pohon skill / perluasan job | P2 | L | Progresi JP | Tinggi |
| Misi sampingan dan bos tambahan | P1 | L | Dunia yang ada | Tinggi |
| Teka-teki lingkungan berbasis vektor | P2 | M | Mesin peta | Sedang |

## Fase 6: Audio

| Tugas | Prioritas | Kompleksitas | Dependensi | Dampak |
|---|---|---|---|---|
| Pengaturan volume terpisah (musik/SFX) | P1 | S | - | Sedang |
| Ambience wilayah dan crossfade musik | P2 | M | audio.mjs | Sedang |
| Verifikasi lisensi semua aset | P0 | S | - | Tinggi |

## Fase 7: QA

| Tugas | Prioritas | Kompleksitas | Dependensi | Dampak |
|---|---|---|---|---|
| Uji semua sistem di peramban desktop dan ponsel | P0 | L | Fase 2-6 | Tinggi |
| Tangkapan sebelum/sesudah dan cek konsol | P0 | M | - | Tinggi |
| Uji tabrakan yang bisa diamati (posisi debug/tes) | P0 | S | - | Sedang |
| Uji autentikasi dan simpan/muat dengan akun asli | P0 | M | Kredensial pengguna | Tinggi |

## Definisi Selesai per Fase

1. Fitur berjalan di build WASM terbaru dan teruji di peramban.
2. Tes Rust dan JavaScript hijau.
3. Tidak menghapus fitur yang sudah bekerja.
4. Tangkapan layar atau log menjadi bukti, bukan klaim.
5. DEVELOPMENT_ROADMAP.md diperbarui statusnya.

## Urutan Eksekusi yang Disarankan

1. Perbaikan kecil P0: petunjuk tombol, pesan duplikat, default skill, jeda pasca-pertarungan.
2. HUD in-game dan arena pertarungan (dampak visual terbesar).
3. Pemisahan layar judul dari autentikasi.
4. Slot simpan (menyentuh server; perlu persetujuan arsitektur).
5. Perluasan konten dan seni.

## Rencana HD-2D (rekonstruksi referensi Octopath Traveler II)

Status: riset dan spesifikasi selesai. Belum ada perubahan pada renderer atau gameplay untuk jalur ini.

Dokumen hasil:
- docs/hd2d/REFERENCE_ANALYSIS.md
- docs/hd2d/HD2D_RENDERING_SPEC.md
- docs/hd2d/COMBAT_SYSTEM_SPEC.md
- docs/hd2d/UI_UX_SPEC.md
- docs/hd2d/ART_DIRECTION.md
- docs/hd2d/AUDIO_DIRECTION.md

| Tahap | Status | Catatan |
|---|---|---|
| 1. Riset referensi | Selesai | Fakta tersitasi; dugaan internal ditandai hipotesis |
| 2. Dekonstruksi teknis | Selesai | 6 dokumen spesifikasi |
| 3. Audit proyek | Sebagian | Kondisi renderer/pertarungan/UI tercatat di spesifikasi |
| 4. Prototipe HD-2D terisolasi | Sebagian | public/hd2d-demo.html: post-processing 2.5D di atas frame WASM. public/hd2d-three.html: scene 3D Three.js interaktif (rumah, pohon, sprite, kamera miring, bayangan, gerak WASD dengan tabrakan, kamera mengikuti dengan zona mati, siang-malam, hujan, air bergerak, pohon transparan, dialog NPC, bloom/DOF/grading). Efek 2D-nya kini bisa diaktifkan di Setelan game utama (opsional, ~0,1 ms/frame); renderer 3D belum diintegrasikan |
| 5. Pipeline aset orisinal | Belum | ComfyUI lokal tersedia; Aseprite pipeline sudah ada |
| 6. Rekonstruksi gameplay | Sebagian | Break/Boost/kelemahan/urutan giliran sudah ada; celah di COMBAT_SYSTEM_SPEC |
| 7. QA iteratif | Sebagian | QA browser dan tes otomatis sudah berjalan |

Batasan yang disepakati: jangan migrasi engine renderer tanpa persetujuan; tiga iterasi penyempurnaan per fitur; aset orisinal saja.
