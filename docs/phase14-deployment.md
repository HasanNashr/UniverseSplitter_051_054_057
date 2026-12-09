# Phase 14 - Deployment Web

Status: build final disajikan di `http://127.0.0.1:3200/`. Deployment
produksi lama TIDAK diubah.

## Prasyarat

- Godot 4.7.2 stable + export template Web yang sama versinya
  (di host ini: `D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe`).
- Python 3 untuk server statis.
- Opsional: `brotli` CLI untuk sidecar `.br` (transfer ~9 MB dari ~11 MB gzip).

## Ekspor

```bash
cd "E:/Tugas/Sem 3/Allin-PR/Tubes/vector-valley-godot"
rm -rf build/web-release && mkdir -p build/web-release
"D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe" \
  --headless --path . --export-release "Web Release" build/web-release/index.html
```

Preset ada di `export_presets.cfg` ("Web QA" debug dengan `qa_bridge`,
"Web Release" tanpa jembatan QA). Jangan mengedit HTML hasil ekspor;
ubah preset lalu ekspor ulang.

## Kompresi

```bash
cd build/web-release
for f in index.wasm index.pck index.js index.html; do
  brotli -q 9 -f -o "$f.br" "$f"    # opsional, dipakai lebih dulu bila ada
done
```

## Menyajikan

```bash
python3 tools/serve_web.py --dir build/web-release --port 3200
```

Server mengirim `Content-Type: application/wasm` untuk `.wasm`, mendukung
`.br`/`.gz` sidecar (atau gzip on-the-fly dengan cache memori), mengirim
`Vary: Accept-Encoding`, dan `Cache-Control: no-cache` untuk QA agar build
baru tidak tertutup cache.

Untuk produksi, gunakan reverse proxy/CDN dengan aturan cache:

- `index.html`, `index.js`: cache pendek + revalidasi.
- `index.wasm`, `index.pck`: path berversi dan cache immutable.
- Publikasikan semua artefak satu build secara atomik; jangan campur JS
  lama dengan WASM baru.
- `.wasm` wajib `application/wasm`; kompresi hanya bila byte body cocok.

## Kebutuhan browser

WebGL2 + WebAssembly 64-bit. Audio baru aktif setelah gesture pertama.
Build ini single-thread, jadi tidak butuh COOP/COEP.

## Kontrol

- Dunia: WASD/panah gerak, Shift lari, E interaksi, F teka-teki, M menu,
  P aksi jalur, K simpan cepat, L muat cepat.
- Menu: WASD/panah pilih, Enter konfirmasi, Esc kembali.
- Sentuh: d-pad dan tombol A/F/P/menu tampil otomatis di layar sentuh
  (atau lebar < 600 px), termasuk tombol F untuk puzzle.
- Battle: A serang, P tangkis, panah pilih.

## Penyimpanan

- Dunia: `SaveService` di `user://vector_valley_proof_save.json`
  (Web: IndexedDB) - dipakai K/L dan tombol Lanjutkan.
- Slot RPG: `user://vector_valley/<profil>/slotN.json` + `local.json`
  dari menu Simpan.
- Tidak ada koneksi ke DB produksi; build ini sepenuhnya lokal.

## Verifikasi setelah deploy

1. Buka `http://127.0.0.1:3200/`, pastikan judul tampil dan tidak ada error konsol.
2. Play -> dunia 8 region, M membuka menu, Esc menutup.
3. K simpan, reload, Lanjutkan - posisi kembali.
4. Cek `curl -sI -H 'Accept-Encoding: br' http://127.0.0.1:3200/index.wasm`
   menampilkan `Content-Encoding: br` dan `Content-Type: application/wasm`.
5. Ukur ulang boot/frame seperti `docs/phase12-web-performance.md`.

## Rollback

Deployment lama tetap berjalan di port/branch lamanya. Rollback = hentikan
server Godot (port 3200) dan kembalikan pengguna ke URL lama; tidak ada
perubahan pada server, database, atau branch legacy dari pekerjaan ini.
