# Konvensi Vector Valley (Godot)

Berlaku untuk semua penambahan kode di repo ini, termasuk sesi agent berikutnya.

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

- Jalankan suite Godot yang relevan sebelum mengklaim selesai. Untuk perubahan dunia: world 372 dan bot playthrough main/full.
- Ekspor `VV_QA_SAVE_ROOT` ke path native Windows yang disposable sebelum menjalankan Godot. Jangan sentuh save asli pengguna.
- Jangan melemahkan asersi tes yang sudah ada; boleh menambah runner baru.
- Jumlah check terverifikasi saat ini: world 444, region layout 671, region terrain 335922, combat 154, UI 271, modern battle 39, math 199, pack assets 475, playthrough main/full PASS.
- Runner yang memakai autoload harus dijalankan sebagai SCENE (mis. `res://tests/combat/CombatTestRunner.tscn`), bukan `-s`.

## Vector Flow V2

- Presentasi V2 ada di `scenes/ui/v2/` + `scripts/ui/v2/` (bukan V3, bukan pengganti shell lama).
- Status paritas per halaman: `docs/V2_PARITY_CHECKLIST.md`. Menu legacy tetap fallback produksi.
- Halaman V2 yang sudah ada: Regu, Inventori, Setelan, Jurnal, Peta. Sisanya disabled di nav V2.
- Toggle `vector_flow/use_v2` (ProjectSetting, default false) di field/world proof.
- Capture QA: `res://tests/benchmark/V2Capture.tscn -- --shot-dir=... [--page=...] [--logical=WxH]`.

## Git dan file

- Jangan commit atau push tanpa izin pengguna.
- Commit atas nama pengguna, bukan identitas agent.
- Line ending LF untuk teks.
- Path untuk program native Windows memakai format `E:/folder/file`, bukan `/e/folder/file`.
