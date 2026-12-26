# Konvensi Vector Valley (Godot)

Berlaku untuk semua penambahan kode di repo ini, termasuk sesi agent berikutnya.

## Prioritas implementasi dan pembagian kerja

- ChatGPT memimpin arah teknis, UI/UX, produksi artwork, perencanaan, dan review eksternal. Codex menangani implementasi fitur, desain teknis, integrasi visual, dan perbaikan bug. Hermes menangani regresi menyeluruh, QA browser, performa, dokumentasi, pengelolaan Git, dan kesiapan rilis.
- Codex memprioritaskan perubahan yang berdampak langsung. Baca sumber dan dokumentasi yang relevan dengan tugas, gunakan arsitektur dan layanan gameplay yang sudah ada, serta gunakan subagent bila tersedia dan bermanfaat.
- Setelah perubahan bermakna, pastikan GDScript berhasil diparse, scene dan resource termuat, dan fitur berjalan melalui smoke test terfokus tanpa error langsung. Tambah tes terarah sesuai risiko atau kompleksitas. Hermes menjalankan regresi penuh, playthrough, audit paritas, QA browser, benchmark berulang, paket bukti visual besar, dan evaluasi rilis, kecuali pengguna meminta pembagian lain.
- Catat checkpoint implementasi di `docs/AGENT_HANDOFF.md` selama pengerjaan. Sertakan hasil, file yang berubah, keputusan penting, validasi, isu atau perilaku yang belum diperiksa, serta langkah berikutnya secara spesifik untuk Hermes. Laporan Codex tetap ringkas.
- Pertahankan perubahan pengguna dan buat checkpoint nondestruktif sebelum perubahan arsitektur besar. Reset atau membuang perubahan memerlukan izin pengguna.

## Development Efficiency Policy (kebijakan permanen)

- Baca hanya file yang relevan. Kelompokkan pekerjaan, pembacaan, dan pemeriksaan independen; jalankan paralel bila tidak saling bergantung. Catat waktu aktual per fase dan hasilnya di handoff atau laporan yang dirujuk handoff.
- Gunakan kembali harness, hasil verifikasi, artefak build/ekspor, SDK, dan cache dependensi yang masih berlaku. Pertahankan pin toolchain Rust/WASM; jangan instal atau bangun ulang yang tidak dibutuhkan.
- Kelompokkan perbaikan sebelum validasi akhir. Utamakan smoke test dan regresi terfokus pada jalur terdampak; jangan ulang tes setara, suite yang tidak terdampak, atau playthrough yang sudah terbukti tanpa alasan. Regresi penuh hanya untuk kebutuhan rilis, risiko lintas sistem, atau permintaan eksplisit.
- Bangun ulang hanya komponen terdampak dan varian ekspor yang diperlukan. Selidiki penyebab kegagalan sebelum mengulang operasi mahal; jangan ubah anggaran performa untuk meloloskan gate (pekerjaan performa yang sudah ditunda tetap di M11).
- Ringkas keluaran tool dan laporan. Bedakan bukti aktual dari hasil lama atau pemeriksaan yang belum dijalankan; jangan klaim verifikasi tanpa bukti.

## Orientasi layar: landscape-only (kebijakan permanen)

- Vector Valley dikembangkan dan diterima untuk **landscape saja**. Resolusi
  desain utama 1280x720. Target wajib: 1280x720, 1920x1080, 1366x768. Target
  sekunder: 960x540 dan mobile landscape.
- Desktop dan WebAssembly landscape adalah platform utama. Dukungan potret
  (mis. 390x844) **ditunda**: kode dan tes potret yang sudah ada dipertahankan,
  tetapi tidak menjadi gate rilis dan tidak boleh menghambat kualitas visual
  landscape. Jangan melemahkan asersi tes potret untuk mendapatkan hasil lulus.
- Prioritaskan komposisi 16:9. Jangan meregangkan seluruh antarmuka secara
  tidak proporsional; skala teks aksesibilitas 100%, 125% dan 150% tetap
  didukung.
- Jangan mengandalkan penguncian orientasi browser (tidak tersedia di semua
  perangkat). Bila perlu, tampilkan notice ringan di viewport potret
  (`scenes/boot/OrientationNotice.tscn`); notice tidak boleh mengubah state
  gameplay, menghapus progres, atau memblokir input.
- `window/handheld/orientation` di `project.godot` harus landscape.
- Kebijakan ini berlaku untuk HUD eksplorasi, menu, battle interface, dialog,
  toko, puzzle vektor, setelan dan build WebAssembly. Terapkan saat sistem itu
  disentuh; jangan merombak semuanya sekaligus.

## Di mana sesuatu ditaruh

- Konten dan layout baru: node di scene `.tscn`, atau resource `.tres`. Contoh: posisi entitas, tile peta, struktur UI, teks, art, angka tuning.
- Perilaku dan logika: script GDScript. Contoh: gerak, collision, rumus damage, aturan puzzle, alur cerita.
- Nilai tuning (kecepatan, damage, biaya, ukuran, timing) dibuka sebagai `@export` atau Resource agar bisa diubah dari inspector tanpa menyentuh kode.
- Elemen yang mengikuti data (baris anggota, tombol per item) boleh dibuat kode, tetapi wadah dan strukturnya tetap node di scene.

## Editor-first (kebijakan permanen)

- Semua konten statis yang ditulis manusia harus terlihat dan bisa diedit di editor Godot tanpa menekan Play: map (TileMapLayer + TileSet), entitas, UI, karakter, animasi, lighting, dan efek.
- Objek yang bisa dipakai ulang dibuat sebagai PackedScene; properti yang masuk akal dibuka lewat `@export`/Resource agar muncul di Inspector.
- Aset visual harus ada di FileSystem dan bisa di-drag ke scene; jangan bergantung pada gambar yang dibuat runtime untuk karya statis.
- Animasi memakai resource native (SpriteFrames, AnimationPlayer, AnimationTree) bila memungkinkan.
- Perubahan manual di editor harus tersimpan setelah save/reopen, dan runtime WAJIB membaca scene/resource itu - jangan menimpanya dengan generasi runtime.
- Tool generasi tidak boleh menimpa hasil editan manusia tanpa persetujuan eksplisit (contoh: `tools/bake_region_terrain.gd` butuh `--force`).
- Tool khusus pengembangan tidak ikut ke build produksi.
- Prosedur lengkap: `docs/GODOT_EDITOR_GUIDE.md`.

## Visibilitas fitur pengembangan (kebijakan permanen)

- Fitur pengembangan yang sudah selesai atau diterima sementara harus terlihat
  lewat F5 editor normal tanpa flag tambahan. Jangan menyembunyikan hasil kerja
  di balik argumen QA khusus kecuali fitur itu belum lengkap atau berbahaya.
- Default rilis produksi dikendalikan terpisah: build export produksi tetap
  memakai aset dan perilaku yang disetujui, dan otomatisasi editor/qa_bridge
  tidak boleh bocor ke sana.
- Sediakan override eksplisit dan terdokumentasi untuk kembali ke perilaku lama
  (contoh: `--legacy-art` mengembalikan artwork karakter tanpa senjata), serta
  catat di handoff.

## Pola wajib saat memindahkan sesuatu dari script ke scene

- Script mengikat node yang ada dengan `get_node_or_null`, dan hanya membangun node bila scene tidak menyediakannya (fallback), supaya pemakaian langsung tanpa scene dan tes lama tetap lulus.
- Pertahankan nama node dan API publik yang sudah dipakai tes.
- Jangan mengubah koordinat peta, collision, portal, skema save, atau aturan math/combat legacy saat merapikan struktur.

## Aset visual (pipeline produksi)

Semua penambahan art mengikuti `docs/ASSET_PIPELINE.md` dan dicatat di
`docs/ASSET_MANIFEST.md`; audit paket sumber ada di
`docs/VECTOR_VALLEY_PACK_AUDIT.md`.

- Pembagian tugas: **artwork visual original (sprite, animasi, portrait, menu
  illustration, enemy/boss, environment, tileset hutan/dungeon, ikon, battle
  background, VFX) diproduksi oleh tim artwork ChatGPT.** Hermes mengerjakan
  post-processing, validasi teknis, konfigurasi SpriteFrames/TileSet, resource
  Godot, komposisi scene editable, penempatan map, implementasi animasi,
  lighting/shadow, shader/particle, testing visual dan fungsional, serta
  kompatibilitas WebAssembly.
- Jangan mendesain ulang karakter kanonik dan jangan memproduksi artwork
  pengganti sendiri. Artwork kanonik dari ChatGPT dihormati apa adanya; kalau
  kurang, tulis permintaan di `docs/ASSET_PRODUCTION_REQUESTS.md`.
- Paket asli disimpan utuh di `assets/source/`. Jangan mengedit file sumber;
  pengolahan menulis ke folder runtime lewat `tools/vector_valley_pack.py`.
- Aset baru harus lolos gate: validasi teknis (`validate`), review visual pada
  screenshot konteks nyata dengan vision analysis, dan suite Godot. Import atau
  kompilasi sukses bukan bukti kualitas visual.
- Karakter memakai SpriteFrames editable (`resources/characters/`), terrain
  memakai TileSet editable, prop memakai PackedScene di
  `scenes/world/props/kampung/`. Runtime tidak boleh menimpa scene/resource
  yang diedit manusia.
- Uji visual dulu di `scenes/world/benchmark/KampungBenchmark.tscn` sebelum
  mengganti map utama. Map utama (data-driven, sudah lolos playthrough) tidak
  diubah hanya karena benchmark terlihat lebih bagus.
- Tanpa vision yang bekerja, aset ditandai `pending-review` - jangan klaim
  sudah diperiksa.

## Verifikasi

- Codex menjalankan validasi terfokus sesuai bagian prioritas implementasi. Untuk QA menyeluruh atas perubahan dunia, Hermes menjalankan suite World dan bot playthrough main/full.
- Ekspor `VV_QA_SAVE_ROOT` ke path native Windows yang disposable sebelum menjalankan Godot. Jangan sentuh save asli pengguna.
- Jangan melemahkan asersi tes yang sudah ada; boleh menambah runner baru.
- Jumlah check terverifikasi saat ini: world 444, region layout 671, region terrain 335922, combat 154, UI 271, modern battle 39, math 199, pack assets 475, playthrough main/full PASS.
- Runner yang memakai autoload harus dijalankan sebagai SCENE (mis. `res://tests/combat/CombatTestRunner.tscn`), bukan `-s`.

## Vector Flow V2

- Presentasi V2 ada di `scenes/ui/v2/` + `scripts/ui/v2/` (bukan V3, bukan pengganti shell lama).
- Status paritas per halaman: `docs/V2_PARITY_CHECKLIST.md`. Menu legacy tetap fallback produksi.
- Halaman V2: Regu, Inventori, Perlengkapan, Skill & Job, Jurnal, Peta, Setelan, Simpan - semuanya sudah ada; menu legacy tetap fallback produksi sampai V2 divalidasi di browser.
- Toggle `vector_flow/use_v2` (ProjectSetting, default false) di field/world proof.
- Capture QA: `res://tests/benchmark/V2Capture.tscn -- --shot-dir=... [--page=...] [--logical=WxH]`.

## Git dan file

- Jangan commit atau push tanpa izin pengguna.
- Commit atas nama pengguna, bukan identitas agent.
- Line ending LF untuk teks.
- Path untuk program native Windows memakai format `E:/folder/file`, bukan `/e/folder/file`.
