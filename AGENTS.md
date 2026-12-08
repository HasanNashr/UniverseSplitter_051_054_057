# AGENTS.md

Panduan singkat untuk agen yang bekerja di repo Vector Valley.

## Posisi proyek

- Branch kerja overhaul HD-2D: `hd2d`. Branch eksperimen lain: `percobaan`.
  Jangan commit ke branch yang tidak diminta pengguna.
- Catatan serah terima sesi ada DI LUAR repo: `G:\GameAlin\PROGRESS.md`.
  Baca itu dulu sebelum audit ulang seluruh repo.
- Master prompt lengkap proyek ada di
  `G:\GameAlin\MASTER_PROMPT_VECTOR_VALLEY_HD2D_OPEN_WORLD_COMPLETE.md`.

## Perintah

```bash
cd game_wasm && cargo test                 # 132 tes Rust
cargo check
wasm-pack build --target web --out-dir ../public/pkg
cd ../server && cargo run                  # http://localhost:3000
cd .. && node --test "tests/"*.test.mjs     # 82 tes JavaScript
python tools/validate_maps.py              # 8 peta
```

Tes JS harus memakai glob di dalam tanda kutip; `node --test tests/` gagal
aneh di host Windows ini.

## Arsitektur singkat

| Berkas | Isi |
|---|---|
| `game_wasm/src/lib.rs` | Engine: state, input, gerak, kamera, pertarungan, render, ekspor WASM |
| `game_wasm/src/world.rs` | Definisi 8 peta, NPC, portal, peti, gerbang, musuh, dialog |
| `game_wasm/src/gfx.rs` | Primitif gambar di atas framebuffer; skala 2x ada di sini |
| `game_wasm/src/assets.rs` | Pixel art 32px hasil pipeline Aseprite/Python. Jangan diedit tangan |
| `game_wasm/src/battle_art.rs` | Arena dan efek pertarungan prosedural |
| `game_wasm/src/party.rs`, `party_art.rs` | Data party/job dan sprite chibi |
| `game_wasm/src/linalg.rs` | Matematika vektor edukatif. Jangan ubah rumus/tes asli |
| `public/index.html` | Halaman game, UI, kontrol, integrasi WASM |
| `public/exploration.mjs` | Renderer lapangan, kamera JS, minimap, jurnal |
| `server/src/main.rs` | Axum + SQLite: login, sesi, simpan/muat |

## Konvensi yang sudah terbukti

- Resolusi: tata letak dan koordinat permainan LOGIS 240x160; framebuffer
  FISIK 480x320 (`SCALE = if cfg!(test) { 1 } else { 2 }`). Semua gambar
  lewat `gfx` supaya skala diterapkan sekali. Jangan menulis indeks buffer
  langsung tanpa memperhitungkan `SCALE`.
- Aset 32px: grid genap `(2x, 2y)` harus identik dengan desain 16px lama
  karena tes berjalan pada SCALE=1 dan mengambil sampel tiap piksel ke-2.
  Detail baru hanya di piksel ganjil. Warna kunci remap runtime tidak boleh
  dicampur.
- Peta: inti lama selalu dipertahankan di (0,0). Perluasan dibuat dengan
  `tools/expand_maps.py` (deterministik, pratinjau ASCII, `--apply`).
  Inti lama dilindungi; perluasan bisa berlapis.
- Entitas baru (NPC/musuh) harus terjangkau dari spawn; validator memeriksa
  ini. Musuh baru ditambahkan di AKHIR array agar bit simpanan `e=` lama
  tidak bergeser.
- File `.rs` memakai CRLF. Skrip Python yang menulisnya harus membaca dengan
  `newline=''` dan menulis balik CRLF.

## QA

- Uji di browser sungguhan untuk perubahan visual: buffer WASM harus
  480x320x4 = 614.400 bita dan terisi penuh. Tes Rust tidak mencakup jalur
  2x (tes berjalan SCALE=1).
- Jangan mengklaim hasil tes yang tidak dijalankan. Tangkapan log/piksel
  adalah bukti, klaim bukan.
- Akun uji QA: `uji-vector` / `Vector-Uji-2026!` (dari README). Jangan pernah
  mengetik kata sandi pengguna lewat tool browser; gunakan vault atau minta
  pengguna.

## Pekerjaan besar: pakai multiagen

Untuk pekerjaan yang sangat besar (beberapa fitur sekaligus, ribuan baris,
banyak berkas), jangan dikerjakan berurutan sendirian:

1. Buat fondasi bersama dulu (field, modul stub, hook) dan pastikan tes hijau.
2. Pecah menjadi unit dengan kepemilikan berkas yang TIDAK tumpang tindih.
3. Jalankan subagen paralel (`delegate_task`), masing-masing di git worktree
   terpisah, dan beri skill spesifik yang relevan (mis. `rust-wasm-canvas-game`,
   `task-briefs`) plus konteks lengkap: path worktree, berkas miliknya,
   antarmuka fondasi, perintah tes, dan larangan commit.
4. Integrasikan hasil satu per satu di branch utama, selesaikan konflik,
   lalu jalankan seluruh tes dan QA sebelum commit.

Jangan menyerahkan dua agen pada berkas yang sama secara bersamaan.

## Batasan

- Jangan migrasi engine renderer (WebGL/Three/Pixi/Phaser) tanpa persetujuan.
- Pertahankan fitur yang sudah bekerja: portal, peti, gerbang, pertarungan,
  job/skill, simpan-muat SQLite, dan tujuan edukatif.
- `.aseprite` adalah sumber yang bisa diedit; PNG dan `assets.rs` adalah
  hasil generate.
