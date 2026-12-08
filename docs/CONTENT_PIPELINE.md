# CONTENT_PIPELINE.md

Cara menambah konten dunia dengan aman.

## Menambah NPC

1. Tambahkan entri `NpcDef` ke array NPC peta itu (buat array baru bila
   `npcs: &[]`).
2. Pilih posisi di tile non-solid dan terjangkau dari spawn. Cari kandidat
   dengan BFS kecil (lihat `tools/validate_maps.py`) atau pratinjau
   `tools/expand_maps.py`.
3. Isi `lines` (dialog pertama), `repeat_lines` (kunjungan berikutnya),
   `set_flag` (0 bila tidak ada), dan `path_action`/`path_text` bila memakai
   aksi jalur (selidik, kutil, pulihkan, istirahat, lapor, misi).
4. Jalankan validator dan tes.

## Menambah papan

`SignDef { x, y, text }`. Papan dibaca dengan tombol A saat berada di/dekat
petaknya. Gunakan bahasa yang menambah cerita atau petunjuk navigasi, bukan
mengulang fakta UI.

## Menambah musuh

1. Tambahkan `EnemyDef` di AKHIR array (bitmask `e=` simpanan lama
   bergantung pada indeks).
2. Posisi harus non-solid dan terjangkau (validator memeriksanya).
3. `kind`: 0 slime, 1 wisp, 2 bat, 4 prisma, 5 penjaga pelabuhan,
   6 Gema Karang.

## Menambah pengawas (trainer)

`TrainerDef { p1, p2, speed }`: patroli bolak-balik. Kedua ujung harus
non-solid dan segmen di antaranya bersih agar tidak tersangkut. Tambahkan di
akhir array. Jika tes menghitung jumlah pengawas, ganti angkanya dengan
`MAPS[n].trainers.len()`.

## Menambah portal

`Portal { x, y, w, h, target, spawn }` dalam piksel.

- Target harus indeks peta yang valid.
- Spawn tujuan harus di luar rect portal sumber (hindari ping-pong).
- Rect harus menutup jalur keluar dan terjangkau dari spawn peta asal.
- Perbarui `docs/WORLD_MAP_GRAPH.json` jika koneksi baru.

## Flag dan simpanan

- Bit flag u8 di `world.rs` sudah terpakai penuh kecuali bit 128 yang
  dicadangkan. Fitur baru dengan progres gunakan kunci tambahan di
  `stage_state v1` (contoh: `sq=` untuk misi sampingan, `vg=` untuk gerbang
  vektor), dengan default 0 untuk simpanan lama.
- Progres mutable per peta (peti dorong, musuh kalah) disimpan di field
  engine dan dipulihkan setelah `set_map`, karena `load_map` menimpa dari
  definisi peta.
- Format baru harus tetap dibaca oleh kode lama (abaikan kunci tak dikenal)
  dan kode baru harus membaca simpanan tanpa kunci sebagai default.

## Menambah peta

Pakai `tools/expand_maps.py` (inti lama dilindungi) atau `tools/genmap.py`
untuk basis baru. Ukuran, tema, dan koneksi dicatat di
`docs/WORLD_DESIGN_DOCUMENT.md` dan `docs/REGION_SPECIFICATIONS.md`.

## Checklist sebelum commit

```bash
python tools/validate_maps.py
cd game_wasm && cargo test
cd .. && node --test "tests/"*.test.mjs
cd game_wasm && wasm-pack build --target web --out-dir ../public/pkg
```

Lalu QA browser: buffer 480x320 penuh, peta/pertarungan tampil, NPC/papan
merespons. Perbarui dokumentasi dan `G:\GameAlin\PROGRESS.md`.
