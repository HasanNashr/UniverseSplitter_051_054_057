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

## Verifikasi

- Jalankan suite Godot yang relevan sebelum mengklaim selesai. Untuk perubahan dunia: world 372 dan bot playthrough main/full.
- Ekspor `VV_QA_SAVE_ROOT` ke path native Windows yang disposable sebelum menjalankan Godot. Jangan sentuh save asli pengguna.
- Jangan melemahkan asersi tes yang sudah ada; boleh menambah runner baru.

## Git dan file

- Jangan commit atau push tanpa izin pengguna.
- Commit atas nama pengguna, bukan identitas agent.
- Line ending LF untuk teks.
- Path untuk program native Windows memakai format `E:/folder/file`, bukan `/e/folder/file`.
