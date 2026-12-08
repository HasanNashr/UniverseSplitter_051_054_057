# PROGRESS — Vector Valley / HD-2D Open World

Catatan serah terima sesi untuk agen berikutnya. Baca file ini dulu sebelum membuka ulang seluruh repo. Rencana panjang ada di DEVELOPMENT_ROADMAP.md; perintah eksekusi ada di G:\GameAlin\MASTER_PROMPT_VECTOR_VALLEY_HD2D_OPEN_WORLD_COMPLETE.md (di luar repo).

## 1. Posisi sekarang

- Tanggal: 2026-12-08. Branch: `hd2d` (5 commit di atas `percobaan`/`bb5f638`).
- Commit: `1244801` dimensi peta per lokasi, `8058e9a` kamera + world buffer, `48819d4` kampung 64x48 + toolkit, `d074aa4` perbaikan QA + roadmap, `8dd38e1` bersih-bersih .pycache.
- Working tree bersih. `percobaan` belum digabung; penggabungan kepercobaan belum diminta.
- Server QA masih mungkin berjalan di background pada port 3000 (sesi sebelumnya: proc_d5f2b9c2f447). Kalau port sudah dipakai proses lain, matikan dulu sebelum `cargo run` — gejalanya curl ke `/pkg/*.wasm` mengembalikan 0 byte.

## 2. Yang selesai dan sudah diverifikasi

- Audit repo, toolchain (cargo 1.98.1, wasm-pack 0.15.1, Node v24.18.0, target wasm32 terpasang).
- `MapDef` kini punya `w`, `h`, `grid: &'static [&'static [u8]]` (baris). Delapan peta lama tetap 15x10. Helper `MapDef::tile/solid_at/px_w/px_h`. `MAP_W`/`MAP_H` lama dihapus; acuannya WIDTH/HEIGHT piksel di lib.rs.
- Kamera overworld: `GameEngine` punya `world_buf` (berukuran peta), `world_stride`, `world_height`, `cam_x`, `cam_y`. Alur render kini `render()` -> `render_world()` (koordinat dunia ke world_buf) -> `blit_camera_view()` (jendela 240x160 ke buffer layar) -> `render_screen_overlay()` (atmosfer, kilat damage, bingkai deteksi, bar HUD). Kamera lerp 0.18 dengan snap <0.4, dibatasi tepi peta, di-snap di `load_map`. Culling memakai `visible_tile_range`.
- Kampung Vektor 64x48 petak (1024x768 px): inti lama 15x10 dipertahankan apa adanya (semua koordinat NPC, papan, spawn, portal lama tetap valid), distrik baru di timur dan selatan. Gerbang hutan di tepi selatan: portal `(160, 752, 32, 16)`, kedatangan dari hutan `(168, 736)`. Tujuh NPC baru dan dua papan distrik.
- Toolkit: `tools/validate_maps.py` (format lama dan baru, exit 0/1/2, mode `--json`) lulus 8/8 peta; `tools/genmap.py` (template grassland/forest/lake, deterministik per seed, emit literal Rust format baru) plus contoh di `tools/generated/`. `tools/village_layout.json` = grid kampung untuk inspeksi.
- Minimap adaptif di `public/exploration.mjs` (`renderMinimap`): gridTemplateRows, aspectRatio, dan gap mengikuti w x h; peta lebar pakai gap 0 supaya sel tidak jadi 0 piksel.
- Verifikasi terakhir: 132 tes Rust, 82 tes JavaScript, validator 8/8, WASM terbangun (public/pkg, abaikan karena di-gitignore), QA browser login -> kampung -> kamera barat-timur -> simpan-muat posisi (13,6) -> 360x800 tanpa luapan -> tanpa galat konsol.

## 3. Keputusan arsitektur (jangan dibalik tanpa alasan)

- Kamera pakai dua buffer, bukan offset di tiap panggilan gambar: alasan 218 titik gambar menempel ke buffer layar dan battle/HUD memakai koordinat layar tetap. Peta 15x10 menghasilkan kamera 0 sehingga tampilan lama identik.
- Resolusi internal DITUNDA pada 240x160. Alasan: seluruh UI battle dan layout HUD di-hardcode koordinat 240x160, dan sprite 16px akan tampak mengecil kalau kanvas dobel tanpa aset baru. Kenaikan ke 480x320 wajib dibarengi gambar ulang aset (bagian 5 master prompt), bukan sekadar ganti konstanta.
- Grid peta sebagai slice baris, bukan JSON runtime: supaya `static MAPS` tetap const, tanpa dependensi parse baru di WASM.
- Rentang tile 0..=11 mengikuti `assets::TILES` (12 sprite: 8 reruntuhan, 9 lapak pasar, 10 dermaga). Jangan kembali ke 0..=7.
- Solid = tile 1 dan 6 saja, plus gerbang tertutup (lihat `is_solid`). Tile 7 (bunga) tetap bisa dilewati.

## 4. Jebakan teknis yang ditemukan sesi ini

- File Rust/CRLF: skrip Python yang menyentuh `game_wasm/src/*.rs` harus baca dengan `newline=''` atau normalisasi `\r\n` dulu, lalu tulis balik CRLF. Patch string pakai `\n` biasa akan gagal cocok.
- Tes JS: `node --test tests/` gagal aneh; pakai `node --test "tests/"*.test.mjs`.
- Tes yang menggambar langsung (`draw_structures` dsb.) membaca `engine.world_buf` lewat helper `wpixel`, bukan `pixel` (pixel = buffer layar hasil blit). Kalau menguji gambar langsung di kampung, set `engine.cam_x/cam_y = 0` dulu supaya petak pojok ikut tergambar.
- `walk_to_map` di world.rs sudah dinaikkan ke 4000 frame untuk kampung besar; jangan dikembalikan ke 500.
- Kalau mengubah modul di `public/*.mjs`, browser meng-cache: matikan cache lewat CDP (`Network.setCacheDisabled`) atau tambahkan versi query pada navigasi, kalau tidak yang jalan masih kode lama.
- Tes `walls_block_line_of_sight` bergantung dinding di petak (7,9) kampung; jangan buka baris 9 kolom 6-7.
- `gate_tiles_are_not_solid` sempat kehilangan atribut `#[test]` (bug lama); sudah dipulihkan, jumlah tes naik126 -> 127.

## 5. Pekerjaan berikutnya (urutan yang disarankan)

1. Resolusi dan aset: naikkan ke 480x320 + tile 32px, gambar ulang sprite lewat pipeline Aseprite (`assets/aseprite/`, MCP `mcp__aseprite__*` tersedia tapi belum diuji sesi ini), sesuaikan canvas di `public/index.html` dan layout battle. Ini prasyarat sebagian besar bab 5, 16-18.
2. Perluasan peta: hutan, danau, gua, reruntuhan naik dari 15x10 ke target bab 9 (mis. hutan 160x160 petak) memakai pola kamera yang sudah jadi; `genmap.py` untuk basis, lalu rapihkan tangan. Perbarui spawn/portal dan jalankan validator.
3. Interior gedung + isi kampung: masuknya gedung butuh pemetaan interior (peta baru + spawn/portal dalam), sesuai bab 10.2.
4. Living world (bab 15): jadwal NPC, varian dialog per wilayah.
5. Dokumen bab 34 yang belum ada: AGENTS.md, docs/PROJECT_CONTEXT.md, WORLD_DESIGN_DOCUMENT.md, ART_DIRECTION.md (pindah/rapikan dari ART_STYLE.md dan docs/hd2d/), PROGRESS.md ini sendiri sudah terpenuhi.
6. QA Playwright (bab 32) masih memakai Chromium/CDP manual; Playwright belum terpasang.

## 6. Perintah penting

```bash
# tes
cd game_wasm && cargo test                 # 132 tes
cd .. && node --test "tests/"*.test.mjs    # 82 tes
python tools/validate_maps.py              # 8 peta

# build dan jalankan
cd game_wasm && wasm-pack build --target web --out-dir ../public/pkg
cd ../server && cargo run                  # http://localhost:3000

# git
git -C G:/GameAlin/UniverseSplitter_051_054_057 status
```

Akun uji QA: `uji-vector` / `Vector-Uji-2026!` (dari README). Simpanannya kini di kampung, slot 1.

## 7. Status terhadap master prompt

Ringkasan per bagian (selesai / sebagian / belum) ada di jawaban sesi 2026-12-08 dan di DEVELOPMENT_ROADMAP.md bagian "Fase 8". Definition of Done (bab 37) mayoritas belum terpenuhi; jangan menyatakan overhaul selesai sebelum bab 5 (resolusi/aset), bab 7-11 (konten), dan bab 16-18 (redesign karakter) beres.
