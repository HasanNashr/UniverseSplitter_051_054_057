# assets/atlas - keputusan Phase 12

Tidak ada atlas yang dibuat. Ini keputusan terukur, bukan pekerjaan yang
tertinggal.

## Angka (dari PCK Web Release, `scripts/perf/pck_report.py`)

| Kelompok | Ukuran di PCK |
|---|---:|
| Semua tekstur terimpor (`.ctex`, 28 tekstur: ikon, potret, tile) | 54.420 bita |
| Sampel audio terimpor (`.sample`, 11 berkas) | 254.197 bita |
| Berkas di `assets/` (shader, material, metadata `.import`) | 14.623 bita |
| Seluruh PCK | 2.567.460 bita |

Total seluruh aset tekstur yang ikut terkirim hanya sekitar 54 KB dari PCK
2,5 MB. Menggabungkan 12 ikon 32px menjadi satu atlas menghemat paling banyak
beberapa kilobyte dan satu-dua draw call, sementara menambah kompleksitas
(`AtlasTexture`, koordinat, risiko regresi visual).

## Kapan atlas mulai layak

Atlas baru masuk akal bila salah satu terjadi:

- tekstur runtime tumbuh melewati ~1-2 MB, atau
- jumlah tekstur terpisah menjadi puluhan dan pergantian tekstur muncul di
  profiler frame, atau
- ada sprite sheet animasi besar (pekerjaan art Phase 11+).

Saat itu, atlas sebaiknya dibuat dari sumber `.aseprite` (bukan PNG hasil),
dengan manifest berisi rect per frame, seperti kontrak di
`docs/migration/ASSET_MIGRATION_PLAN.md`.
