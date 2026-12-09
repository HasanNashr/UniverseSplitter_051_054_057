# Phase 5 - Vector Flow UI (Godot)

Bukti untuk Fase 5 roadmap: hub, title, HUD, controller menu native, pratinjau
Inventori/Perlengkapan/Skill & Job, fokus/Esc bertingkat, motion storyboard,
dan reduced motion. Semua tangkapan berasal dari Web build (`build/phase5/`,
port 3203, sesi browser `vv-phase5`).

## Perintah

```bash
# Tes UI headless (butuh autoload proyek; 117 pemeriksaan)
godot --headless --path . res://tests/ui/TestRunner.tscn

# Ekspor Web QA (preset "Web QA", thread_support=false)
godot --headless --path . --export-release "Web QA" build/phase5/index.html

# Sajikan
python -m http.server 3203 --directory build/phase5
```

## Metrik

| Item | Target | Hasil |
|---|---|---|
| Tes UI | 0 gagal | **117 pemeriksaan, 0 gagal** |
| Buka menu | 220 ms | 220 ms terjadwal (reduced: 80 ms) |
| Ganti halaman | 120-160 ms | 140 ms (reduced: 80 ms) |
| Crossfade karakter | 100-140 ms | 120 ms (reduced: 80 ms) |
| Tutup menu | 140-180 ms | 180 ms, urutan terbalik `footer>body>header` |
| Seleksi / feedback | 60-90 / <=50 ms | 70 / 50 ms |
| Esc bertingkat | halaman -> hub -> tutup | terverifikasi lewat key event CDP `Escape` |
| Fokus | pulih satu tingkat | unit test: fokus kembali ke tombol nav |
| Form ganda | tidak ada | unit test: id aksi unik di hub + 8 halaman |
| Ukuran | 1280x720, 844x390, 390x844 | ketiga ukuran diverifikasi dengan screenshot + vision |
| Resize saat menu terbuka | tidak rusak | 1280x720 -> 390x844 -> 844x390 |

Durasi di atas adalah durasi animasi yang dijadwalkan tween (diukur oleh
`VfMotion`). Wall-clock di browser headless tidak dipakai sebagai bukti karena
tab tanpa fokus diturunkan ke ~1 fps oleh Chromium; setelah
`Page.bringToFront` satu frame delta besar bisa menyelesaikan tween lebih awal.
Nilai game-time tetap tepat sesuai target.

## Tangkapan

`1280x720-*` (desktop):

- `00-title`, `01-field-hud`, `02-hub`
- `03-inventory`, `03-gear`, `03-jobs`, `03-journal`, `03-map`, `03-party`,
  `03-settings`, `03-save`, `04-save-after` (setelah Enter di tombol Simpan:
  slot terisi "Tersimpan")

`844x390-*` (landscape pendek): `00-title`, `01-field-hud`, `02-hub`,
`03-inventory`, `03-gear`, `03-jobs`

`390x844-*` (portrait): `00-title`, `01-field-hud`, `02-hub`, `03-inventory`,
`03-gear`, `03-jobs`

## Catatan

- Data pratinjau berasal dari kontrak legacy (`data/legacy/v1`): HP dari trace
  `battle.seed7`, JP dari kasus `job_progress` "v2-valid", persediaan awal
  10 koin / 1 tonik. Tidak ada angka yang dikarang di UI.
- Save memakai `SaveService` yang sama (schema v1, IndexedDB di web).
- Cue audio memakai `AudioStreamWAV` yang sudah ada di autoload `AudioService`.
- Controller fisik dan kualitas audio belum diuji (hanya keyboard CDP,
  gamepad sintetis lewat InputMap bawaan).
- Dunia field masih stub Fase 2; Fase 5 mengerjakan lapisan UI.
