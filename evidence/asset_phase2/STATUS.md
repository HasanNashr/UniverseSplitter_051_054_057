# Vector Valley - current development status

Tanggal: 11 Desember 2026. Branch: `godot-engine` (HEAD `0f21a74` + pekerjaan
belum di-commit di working tree).

## Engine dan target

- Godot 4.7.2, renderer Compatibility, target desktop + WebAssembly.
- Web export terakhir: build berhasil, boot di Chromium, masuk field, karakter
  pack tampil, tanpa error.
- Resolusi logis dunia 240x160, viewport project 1280x720, stretch
  `canvas_items`.

## Yang sudah jalan

- 8 region playable: Kampung, Hutan, Danau, Gua Proyeksi, Reruntuhan, Menara
  Prisma, Pasar, Pelabuhan.
- Battle turn-based, menu Vector Flow (8 halaman), save/load 3 slot, quest,
  dialog, puzzle matematika (vector gate, forest current, harbor chart).
- Arsitektur editor-first: region scene berisi TileMapLayer dan marker entitas,
  scene entitas reusable, SpriteFrames/TileSet/Theme/legacy content sebagai
  resource editable.
- Integrasi paket aset: karakter party pack, prop kampung, benchmark
  KampungBenchmark.tscn, decor di Kampung playable.

## Verifikasi terakhir

| Suite | Hasil |
| --- | --- |
| world | 444 passed |
| region terrain | 335.922 passed |
| region layout | 671 passed |
| pack asset guard | 427 passed |
| combat | 154 passed |
| rpg | 67 passed |
| vfx | 157 passed |
| cinematics | 77 passed |
| ui | 271 passed |
| math | 199 passed |
| data legacy | 519 passed |
| playthrough main/full | PASS, ending tercapai tanpa teleport/state write |
| WebAssembly | export + boot + field di Chromium |

## Aset yang ada

- Atlas karakter 4 arah (96x96 cell, kaki y=88): Vektor, Lina, Bram, Sari.
- 14 prop kampung + scene editable, TileSet kampung, benchmark scene.
- Portrait generated: Vektor, Lina, Bram accepted; Sari pending.
- Terrain atlas kampung (sampler) + versi bersih.

## Yang belum

Lihat `ASSET_PRODUCTION_REQUESTS.md`: animasi idle bernapas, run, animasi
combat/cast/guard/hit/victory/defeat, ekspresi wajah, menu illustration,
enemy/boss, tileset hutan/dungeon/interior, ikon UI transparan, battle
background, VFX. Integrasi terrain paket ke map utama juga belum (butuh
validasi collision/portal terpisah).

## Catatan

- Tidak ada commit yang dibuat; instruksi pengguna adalah commit hanya setelah
  otorisasi eksplisit.
- Source artwork asli disimpan di `assets/source/`.
