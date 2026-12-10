# Phase 12 - Performa Web final

Status: diukur ulang di worktree `phase12-perf` (basis commit `226173e`,
Godot 4.7.2 stable, renderer Compatibility, Web single-thread). Semua angka
di bawah berasal dari build Web yang benar-benar diekspor dari worktree ini
dan dijalankan di browser Chromium headless, bukan perkiraan. Angka lama
(commit `5ad00ae`) diganti karena PCK sudah bertambah sejak itu.

## Ringkasan

| Area | Hasil terukur |
|---|---|
| Transfer | 40,41 MiB mentah -> **7,83 MiB** Brotli q11 (-80,6%) |
| Boot | 3,9-7,6 dtk (dominan kompilasi wasm, bukan transfer) |
| Frame | p50 5,5-6,6 ms, p95 6,1-7,3 ms (headless, tanpa vsync) |
| Lonjakan | buka menu 316 ms, ganti wilayah 36-55 ms |
| Memori | 55,4 MiB saat masuk dunia; datar di 20 siklus menu dan 5 wilayah |
| PCK | 2.567.460 B; dengan `tests/*` dikeluarkan 2.431.104 B (-5,3%) |

## Artefak dan ukuran transfer

Web Release dari worktree ini (`build/phase12/release`), sidecar dibuat
dengan `scripts/perf/precompress_web.py`:

| Berkas | Mentah | br q11 | gz -9 |
|---|---:|---:|---:|
| index.wasm | 39.514.754 | 7.095.787 | 10.074.695 |
| index.pck | 2.567.460 | 1.055.023 | 1.093.884 |
| index.js | 279.815 | 59.854 | 68.660 |
| index.html | 5.462 | 1.712 | 2.207 |
| index.audio.worklet.js | 7.298 | 1.820 | 2.197 |
| index.audio.position.worklet.js | 2.973 | 895 | 1.162 |
| **Total** | **42.377.762** | **8.215.091** | **11.242.805** |

Catatan penting yang ditemukan saat mengukur: tanpa sidecar, browser yang
mengirim `Accept-Encoding: br, gzip` dilayani `tools/serve_web.py` **tanpa
kompresi sama sekali** - server memilih `br` lebih dulu, lalu membatalkannya
karena modul brotli tidak ada dan tidak ada sidecar, alih-alih jatuh ke gzip.
Jadi kondisi "sebelum" yang nyata di browser adalah 42,4 MB mentah, dan
sesudah sidecar 8,2 MB. `Vary: Accept-Encoding` dan `Content-Encoding: br`
sudah diverifikasi lewat `curl -I`.

## Boot

`title_ready` dari `__vvMarks` milik game, satu sesi browser baru per sampel
(3 sampel per kondisi, host dipakai bersama proses lain sehingga varians besar):

| Kondisi | Sampel (ms) | Median |
|---|---|---:|
| Tanpa sidecar | 5.890 / 3.872 / 7.101 | 5.890 |
| Dengan sidecar br | 5.439 / 3.869 / 7.580 | 5.439 |

Perbedaan antar kondisi **tidak terukur** di localhost: durasi fetch wasm
hanya 143-153 ms (39,5 MB) vs 158-190 ms (7,1 MB) - dekompresi menggantikan
waktu transfer. Rincian satu boot: dokumen selesai dimuat ~145 ms, lalu
~5,3 dtk berikutnya adalah kompilasi/instansiasi wasm + init engine + scene
judul. Muat ulang hangat (tab yang sama): 992 ms (n=1, tanpa sidecar) dan
450-653 ms (n=3, median 592, dengan sidecar).

Implikasi: sidecar menang di jaringan sungguhan (32,6 MiB lebih sedikit;
pada 20 Mbps itu ~13 dtk lebih cepat - proyeksi aritmetika, belum diuji di
jaringan nyata), tetapi tidak mempercepat boot lokal karena biaya terbesar
ada di kompilasi wasm, bukan transfer.

## Frame time

Headless berjalan tanpa vsync (~178 fps di desktop 1280x720). Angka p50/p95
dari sampler `requestAnimationFrame` di dalam halaman.

| Skenario | n | p50 | p95 | max |
|---|---:|---:|---:|---:|
| Judul, 1280x720 | 903 | 5,5 ms | 6,1 ms | 16,9 ms |
| Dunia diam (idle) | 900 | 5,6 ms | 6,2 ms | 14,6 ms |
| Dunia diam (build QA) | 304 | 6,6 ms | 7,3 ms | 10,4 ms |

Lonjakan satu frame (bukan p95 - kejadian tunggal, dihitung terpisah):

| Aksi | max frame | frame > 33 ms |
|---|---:|---:|
| Buka menu (instansiasi MenuHub) | 315,8 ms | 1 |
| Tutup menu | 15,5 ms | 0 |
| Ganti wilayah | 54,9 ms | 1 |
| Kembali ke wilayah awal | 35,9 ms | 1 |

Buka menu adalah hitch terbesar yang bisa disentuh: dari suite native,
`MenuHub.tscn` butuh muat 146-159 ms + siap 66-79 ms, sisanya overhead browser.

## Memori dan kebocoran

Diukur dari `engine.rtenv.HEAP8.buffer.byteLength` (memori linear wasm).

- Judul: 40.304.640 B (38,4 MiB).
- Masuk dunia: 58.064.896 B (55,4 MiB).
- Siklus menu (build QA, `MenuHub` dibuka/ditutup lewat Esc 20 kali,
  `__vvMenuState` memverifikasi status): 20/20 siklus berhasil. Memori naik
  sekali ke 69.730.304 B (66,5 MiB) di siklus pertama lalu **datar persis**
  sampai siklus ke-20 - tidak ada pertumbuhan monoton.
- 5 perpindahan wilayah (build Release, `region:` 0->1->2->3->4->0):
  kelima peta mendarat benar dan memori tetap 58.064.896 B.

Temuan sampingan (bukan area Phase 12, perlu diperbaiki di `scripts/ui`):
suite perf mendeteksi **16 node `TextureRect` yatim per buka menu** (336 untuk
21 buka). Sumbernya `scripts/ui/vf_page.gd:135-144`: ikon dibuat lewat
`VfWidgets.icon(...)`, lalu variabelnya diganti `TextureRect` baru tanpa
membebaskan yang lama. Kebocoran ini kecil (memori tetap datar di browser)
tetapi menumpuk tiap kali menu dibuka.

## Komposisi PCK dan filter ekspor

`python scripts/perf/pck_report.py build/phase12/release/index.pck --exclude tests/`
(323 berkas, muatan 2.464.866 B):

| Kelompok | Bita |
|---|---:|
| data (maps.json 1.019.910, entities, formulas, dialogues, traces) | 1.432.199 |
| scripts | 429.907 |
| .godot (sampel audio terimpor) | 315.160 |
| tests | 132.857 |
| core | 124.407 |
| assets (shader, material, metadata impor) | 14.623 |
| autoload / scenes / root | 15.713 |

`tests/*` ikut terkirim ke pemain karena `export_filter="all_resources"`.
Eksperimen nyata di salinan scratch (bukan repo ini) dengan
`exclude_filter="docs/*, evidence/*, build/*, tests/*"`:

| PCK | Mentah | br q11 |
|---|---:|---:|
| Semula | 2.567.460 | 1.055.023 |
| Tanpa `tests/*` | 2.431.104 | 929.138 |
| Selisih | -136.356 (-5,3%) | -125.885 (-11,9%) |

Build hasil filter tersebut sudah diuji di browser: boot, masuk dunia, dan
pindah ke wilayah 2 (Danau Titik) berjalan benar.
Catatan: `data/legacy/v1/traces/battle.seed7.json` dipakai runtime
(`scripts/ui/vf_data.gd`), jadi traces jangan dikeluarkan asal-asalan.

## Staging asinkron

`scripts/perf/async_stager.gd` (`AsyncStager`) memuat sekumpulan resource
tanpa menahan satu frame lama. Di platform ber-thread ia memakai
`ResourceLoader.load_threaded_*`; di Web single-thread ia memotong pemuatan
antar resource dengan anggaran waktu per frame.

Diuji headless (`tests/perf`): 9 scene UI/VFX, anggaran 2 ms - total 415,3 ms
dalam 9 frame dengan potongan terbesar 261,8 ms. Artinya irisan membatasi
blocking *antar* resource, tetapi satu scene berat tetap menahan frame selama
load-nya (tidak bisa dipotong tanpa mengubah scene/asetnya). Manfaat
terbesarnya adalah memindahkan pemuatan ke saat idle: bila `MenuHub` dimuat
di layar judul, lonjakan 316 ms saat klik menu tinggal bagian instansiasi +
`_ready`. Integrasi itu ada di `scripts/world/world_proof.gd` (bukan area
Phase 12), jadi belum diterapkan.

## Optimasi yang diterapkan / diuji

1. **Sidecar Brotli/gzip** - `scripts/perf/precompress_web.py` membuat
   `.br` (q11) dan `.gz` (-9) untuk artefak Web; `tools/serve_web.py` sudah
   memilih sidecar lebih dulu. Transfer browser turun 42,4 MB -> 8,2 MB.
2. **Filter ekspor** - `tests/*` terbukti menghemat 136 KB PCK (-12%
   terkompresi); disarankan diterapkan lewat `export_presets.cfg`.
3. **Atlas tekstur** - tidak dibuat, dengan alasan terukur: seluruh tekstur
   terimpor yang dikirim hanya 54.420 B (28 tekstur), lihat
   `assets/atlas/README.md`.
4. **wasm-opt -Oz** (binaryen 2026, opsi fitur exception-handling, SIMD,
   bulk-memory): 39.514.754 -> 38.177.006 B (-3,39% mentah, -0,72% setelah
   Brotli) dengan biaya build 3,5 menit. Build hasilnya terbukti boot, tetapi
   keuntungan sekecil itu tidak sepadan dengan biaya build dan risiko
   perubahan wasm; **tidak dipakai**.
5. **Audio QOA** dan tier VFX dari Phase 11 tetap berlaku (tidak diubah).

## Setelan persis yang perlu diterapkan

1. `export_presets.cfg`, kedua preset Web:
   `exclude_filter="docs/*, evidence/*, build/*, tests/*"` (terukur:
   PCK -136.356 B mentah, -125.885 B br).
2. Setelah ekspor, jalankan
   `python scripts/perf/precompress_web.py <dir-ekspor>` dan sajikan dengan
   `tools/serve_web.py` (atau server lain yang mengirim `Content-Encoding`
   sesuai sidecar). Tanpa ini browser menerima wasm 39,5 MB.
3. Tidak ada setelan `project.godot` yang perlu diubah untuk hasil ukur ini;
   `thread_support=false`, `extensions_support=false`, dan
   `vram_texture_compression/for_mobile=false` sudah tepat.

## Perintah reproduksi

```bash
GODOT="D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe"
"$GODOT" --headless --path . --import --quit
"$GODOT" --headless --path . --export-release "Web Release" build/phase12/release/index.html
"$GODOT" --headless --path . --export-release "Web QA" build/phase12/qa/index.html
python tools/serve_web.py --dir build/phase12/release --port 3208
python tools/serve_web.py --dir build/phase12/qa --port 3209
python scripts/perf/precompress_web.py build/phase12/release
python scripts/perf/pck_report.py build/phase12/release/index.pck --exclude tests/
"$GODOT" --headless --path . res://tests/perf/PerfRunner.tscn
```

## Belum diverifikasi

- Perangkat fisik (HP/tablet), Safari/Firefox, dan layar 60 Hz nyata dengan
  vsync; angka FPS di atas semuanya headless.
- Waktu boot di jaringan nyata (baru aritmetika dari ukuran transfer).
- Integrasi `AsyncStager` ke `world_proof.gd` (preload menu saat idle).
- Efek filter `tests/*` pada preset "Web QA" untuk keperluan QA (build QA
  biasanya justru ingin membawa tes).
