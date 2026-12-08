# PROJECT_CONTEXT.md

Konteks proyek Vector Valley untuk sesi agen berikutnya. Ringkas dan faktual;
perbarui bila keadaan berubah.

## Apa ini

Vector Valley adalah JRPG edukasi berbasis peramban untuk praktikum Aljabar
Linear (Bab 3: Ruang Vektor Euclidean). Mahasiswa memainkan RPG gaya GBA dan
mengerjakan implementasi vektor di `linalg.rs` serta persistensi SQLite.
Proyek juga dikembangkan menjadi JRPG HD-2D open-world sesuai master prompt di
luar repo.

## Stack

- Mesin permainan: Rust -> WebAssembly (`game_wasm/`), renderer framebuffer RGBA
  manual ke `<canvas>` 2D.
- Frontend: HTML/CSS/ES modules di `public/` tanpa framework.
- Server: Axum + SQLite (`server/`), hash kata sandi Argon2id.
- Migrasi basis data: `migrations/` (`01_init.sql`, dst).
- Alat: Python (PIL) untuk aset dan validasi peta; Node hanya untuk tes JS.

## Status saat ini (ringkas)

- Resolusi internal 480x320 (2x tata letak logis 240x160), aset 32px.
- 8 peta: Kampung Vektor 64x48; Hutan 160x160; Danau, Gua, Reruntuhan,
  Menara, Pasar, Pelabuhan 96x96.
- Kamera dunia dua buffer, minimap adaptif, jurnal wilayah.
- Pertarungan giliran lengkap: turn order, kelemahan, Break, Boost, AP/BP,
  timing serang/parry/elak, status, bos Prisma, Gema Karang.
- Progresi: job utama/sekunder, skill pohon, perlengkapan, talisman,
  inventori koin/tonik, tiga slot simpan.
- Tes: 132 Rust, 82 JavaScript; validator peta 8/8.

## Batasan yang disepakati

- Jangan mengganti engine renderer tanpa persetujuan.
- Aset orisinal saja, atau aset berlisensi dengan atribusi.
- Matematika edukatif di `linalg.rs` dipertahankan.
- Fokus satu fase pada satu waktu; vertical slice yang lengkap lebih penting
  daripada banyak peta setengah jadi.

## Dokumen terkait

- `README.md` -- panduan instalasi dan tugas kuliah.
- `DEVELOPMENT_ROADMAP.md` -- status per fase dan rencana HD-2D.
- `ART_STYLE.md`, `docs/ART_DIRECTION.md` -- arah seni.
- `docs/WORLD_DESIGN_DOCUMENT.md` -- desain dunia dan peta.
- `docs/hd2d/` -- riset referensi, spesifikasi renderer/pertarungan/UI/audio.
- `G:\GameAlin\PROGRESS.md` -- catatan serah terima sesi (di luar repo).

## Perintah penting

```bash
cd game_wasm && cargo test
cd game_wasm && wasm-pack build --target web --out-dir ../public/pkg
cd server && cargo run                      # http://localhost:3000
python tools/validate_maps.py
node --test "tests/"*.test.mjs
```
