# Asset production pipeline - Vector Valley

Alur ini dipakai untuk setiap aset baru. Tujuannya: aset yang masuk game
sudah lolos validasi teknis, sudah dilihat secara visual di konteks
permainan, dan tetap bisa diedit manusia di Godot Editor.

## Prinsip

1. **Sumber asli tidak pernah diubah.** Paket asli disimpan di
   `assets/source/vector_valley_pack/`. Semua pengolahan menulis ke folder
   runtime terpisah dan deterministik (bisa diulang).
2. **Editor-first.** Konten statis disimpan sebagai scene/resource Godot
   (`.tscn`, `.tres`), bukan dibangun runtime. Script generator hanya alat
   pengembangan dan menolak menimpa hasil editan tanpa `--force`.
3. **Tidak ada klaim visual tanpa bukti.** Import sukses bukan berarti
   kualitas bagus. Setiap perubahan visual di-capture lalu diperiksa dengan
   vision analysis (atau dilaporkan gagal diperiksa).
4. **Preserve gameplay.** Map, portal, quest, collision, dan save tidak boleh
   berubah saat merapikan art. Suite Godot dan playthrough harus tetap lulus.

## Struktur folder

```
assets/source/vector_valley_pack/     paket asli (jangan diedit)
assets/world/actors/pack/             atlas karakter runtime
assets/world/props/kampung/           PNG prop runtime
assets/world/terrain/pack/            atlas terrain + versi bersih
resources/characters/pack_*_frames.tres   SpriteFrames editable
scenes/world/props/kampung/*.tscn     prop reusable
scenes/world/entities/PackActor.tscn  aktor 4 arah reusable
scenes/world/benchmark/KampungBenchmark.tscn  benchmark visual
tests/benchmark/BenchmarkCapture.tscn capture QA
tools/vector_valley_pack.py          staging + validasi
tools/build_pack_resources.gd        resource builder
tools/build_kampung_benchmark.gd     komposisi benchmark
docs/assets/vector_valley_pack_validation.json  laporan mesin
```

`<godot>` di bawah ini adalah binary Godot 4.7.2 proyek ini.

## Langkah produksi

1. **Staging dan validasi teknis**

   ```
   python tools/vector_valley_pack.py stage
   python tools/vector_valley_pack.py validate
   ```

   `stage` menyalin kandidat produksi, memangkas margin transparan prop, dan
   membuat atlas terrain bersih (crop garis grid 1 px + mirror pad).
   `validate` menulis laporan JSON: ukuran, mode, cell, baseline kaki per
   frame, clipping, alpha prop, skor seam per tile, dan daftar tile yang
   masih punya edge gelap. `clean_atlas_dark_edge_tiles` harus kosong.

2. **Import ke Godot** (PNG baru perlu .import):

   ```
   <godot> --headless --editor --path . --quit
   ```

3. **Bangun resource editable**

   ```
   <godot> --headless --path . -s tools/build_pack_resources.gd
   <godot> --headless --path . -s tools/build_pack_resources.gd -- --force
   ```

   Menghasilkan SpriteFrames karakter (region 96x88, kaki di dasar),
   TileSet 10x10 dengan collision air, prop scenes, dan `PackActor.tscn`.
   Tanpa `--force` file yang sudah ada dilewati.

4. **Komposisi benchmark**

   ```
   <godot> --headless --path . -s tools/build_kampung_benchmark.gd -- --force
   ```

   Hanya setelah `--force` scene ditulis ulang. Setelah itu scene adalah
   sumber kebenaran: edit manual di editor dan jangan jalankan generator
   lagi tanpa sengaja.

5. **Capture dan review visual**

   ```
   <godot> --path . res://tests/benchmark/BenchmarkCapture.tscn -- \
       --shot-dir=E:/Hermes/cache/scratch/vv_bench_shots
   ```

   Screenshot 1280x720 per framing. Untuk vision, perkecil ke 960x540 JPEG
   (PNG penuh sering timeout di endpoint vision lokal). Periksa hasilnya
   dengan vision analysis; perbaiki temuan lalu ulangi.

6. **Regresi gameplay**

   ```
   export VV_QA_SAVE_ROOT="E:/Hermes/cache/scratch/vv_qa_saves"
   <godot> --headless --path . -s tests/world/run_tests.gd
   <godot> --headless --path . -s tests/world/run_region_terrain_tests.gd
   <godot> --headless --path . -s tests/world/run_region_layout_tests.gd
   <godot> --headless --path . res://tests/world/PlaythroughRunner.tscn -- --plan=main
   ```

   `VV_QA_SAVE_ROOT` harus path native Windows (`E:/...`), bukan path MSYS.

## Gate kualitas aset

Aset diterima hanya jika:

- Teknis: RGBA (atau format yang disengaja), ukuran kelipatan frame, tidak
  terpotong cell, baseline kaki konsisten, alpha bersih, tidak ada edge gelap.
- Visual: diperiksa di konteks (screenshot), bukan hanya file terpisah.
  Pixel art kecil diperiksa pada salinan nearest-neighbor 2-4x.
- Integrasi: tetap editable di editor (scene/resource, Inspector).
- Gameplay: suite dan playthrough lulus, tidak ada perubahan state/teleport.

Aset yang gagal gate tetap di `source/` dan dicatat `pending` di
`docs/ASSET_MANIFEST.md`, bukan dipaksakan masuk.

## Tool yang tersedia di host ini

Terverifikasi berfungsi (cek ulang sebelum mengklaim):

- Godot 4.7.2: `E:/Hermes/tools/godot-4.7.2/`
- Python + Pillow, FFmpeg: `E:/Hermes/tools/`
- Aseprite 1.3.17: `E:/Aseprite/Aseprite.exe` (mendukung `--batch`)
- Blender 5.1.2: `E:/Blender/blender.exe` (`-b` untuk headless)
- ComfyUI: `E:/AI/ComfyUI` (`.venv` dengan torch cu128, server
  `--listen 127.0.0.1 --port 8188`). Model: SDXL base, SD 1.5, LoRA
  `pixel-art-xl`, ControlNet SD1.5 lineart/openpose, IP-Adapter plus SD15 +
  CLIP-ViT-H. GPU RTX 2060 SUPER 8 GB.
- Vision analysis untuk review aset.

ComfyUI, Aseprite, dan Blender tidak ada di PATH - panggil dengan path
absolutnya. Pada sesi sebelumnya ketiganya sempat dilaporkan tidak tersedia
karena hanya environment Python aktif yang diperiksa; paket asetnya tidak
berubah, hanya alatnya sekarang terverifikasi.
